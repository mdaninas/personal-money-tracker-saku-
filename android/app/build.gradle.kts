import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "id.sakuku.saku"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "id.sakuku.saku"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}

// Cargo cross-compiles the same financial engine for phones and x64 emulators.
val nativeDir = rootProject.file("../native")
val localTools = rootProject.file("../.tools")
val host = when {
    System.getProperty("os.name").startsWith("Windows") -> "windows-x86_64"
    System.getProperty("os.name").startsWith("Mac") -> "darwin-x86_64"
    else -> "linux-x86_64"
}
val isWindows = host.startsWith("windows")
val sdk = Properties().apply {
    rootProject.file("local.properties").inputStream().use { load(it) }
}.getProperty("sdk.dir") ?: System.getenv("ANDROID_HOME")
val llvm = File(sdk, "ndk/${android.ndkVersion}/toolchains/llvm/prebuilt/$host/bin")
val clang = llvm.resolve(if (isWindows) "clang.exe" else "clang")
val jniDir = layout.buildDirectory.dir("generated/rustJni").get().asFile
android.sourceSets.getByName("main").jniLibs.srcDir(jniDir)

val targets = mapOf(
    "arm64-v8a" to "aarch64-linux-android",
    "armeabi-v7a" to "armv7-linux-androideabi",
    "x86_64" to "x86_64-linux-android",
)
val rustLibraries = targets.map { (abi, target) ->
    val lib = jniDir.resolve("$abi/libsaku.so")
    val linkerTarget = target.replace("armv7-", "armv7a-")
    val key = target.uppercase().replace('-', '_')
    tasks.register<Exec>("cargoBuild${key}") {
        inputs.files(fileTree(nativeDir.resolve("src")), nativeDir.resolve("Cargo.toml"),
            nativeDir.resolve("Cargo.lock"))
        inputs.property("ndk", clang.absolutePath)
        outputs.file(lib)
        workingDir(nativeDir)
        val localCargo = localTools.resolve("cargo/bin/cargo.exe")
        if (isWindows && localCargo.isFile) {
            environment("CARGO_HOME", localTools.resolve("cargo").absolutePath)
            environment("RUSTUP_HOME", localTools.resolve("rustup").absolutePath)
            environment("PATH", "${localCargo.parent};${System.getenv("PATH")}")
        }
        val cargo = if (isWindows && localCargo.isFile) localCargo.absolutePath else "cargo"
        environment("CARGO_TARGET_${key}_LINKER", clang.absolutePath)
        environment("CARGO_TARGET_${key}_RUSTFLAGS",
            "-Clink-arg=--target=${linkerTarget}24 -Clink-arg=-Wl,-z,max-page-size=16384")
        commandLine(cargo, "build", "--locked", "--release", "--target", target,
            "--target-dir", nativeDir.resolve("target"))
        doLast {
            nativeDir.resolve("target/$target/release/libsaku.so").copyTo(lib, overwrite = true)
        }
    }
}
tasks.named("preBuild") { dependsOn(rustLibraries) }

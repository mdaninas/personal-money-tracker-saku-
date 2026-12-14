use crate::ledger::Ledger;
use crate::Result;
use std::fs::{self, File};
use std::io::{self, BufWriter, Write};
use std::path::Path;

pub fn load(path: &Path) -> Result<Ledger> {
    let bytes = match fs::read(path) {
        Ok(bytes) => bytes,
        Err(err) if err.kind() == io::ErrorKind::NotFound => return Ok(Ledger::empty()),
        Err(_) => return Err("Data tidak dapat dibaca dari perangkat."),
    };
    let ledger: Ledger = serde_json::from_slice(&bytes)
        .map_err(|_| "Data tidak dapat dibaca. File asli tetap disimpan.")?;
    ledger.validate()?;
    Ok(ledger)
}

pub fn save(path: &Path, ledger: &Ledger) -> Result<()> {
    // The app owns this file and the adjacent .tmp file in its private directory.
    // A crash before rename leaves the last committed ledger in place.
    let mut temporary = path.as_os_str().to_os_string();
    temporary.push(".tmp");
    let write = || -> io::Result<()> {
        let mut file = BufWriter::new(File::create(&temporary)?);
        serde_json::to_writer(&mut file, ledger)?;
        file.flush()?;
        file.get_ref().sync_all()?;
        drop(file);
        fs::rename(&temporary, path)
    };
    if write().is_err() {
        let _ = fs::remove_file(&temporary);
        return Err("Gagal menyimpan transaksi. Periksa ruang penyimpanan perangkat.");
    }
    // After rename the update is committed. Flush the directory where supported.
    #[cfg(unix)]
    if let Some(directory) = path.parent() {
        let _ = File::open(directory).and_then(|file| file.sync_all());
    }
    Ok(())
}

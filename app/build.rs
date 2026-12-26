use std::{env, fs, path::Path};

fn main() {
    slint_build::compile("ui/main.slint").unwrap();
    // icône et fiche du programme (nom, version), vues par l'Explorateur : un fichier .res écrit ici, sans outil de plus
    println!("cargo:rerun-if-changed=../brand/rlc.ico");
    if env::var("CARGO_CFG_TARGET_ENV").as_deref() != Ok("msvc") { return }
    let ico = fs::read("../brand/rlc.ico").expect("rlc.ico");
    let mut res = entry(0, 0, &[]);
    let n = u16::from_le_bytes([ico[4], ico[5]]);
    let mut group = ico[..6].to_vec();
    for i in 0..n as usize {
        let e = &ico[6 + 16 * i..22 + 16 * i];
        let (len, at) = (u32::from_le_bytes(e[8..12].try_into().unwrap()) as usize, u32::from_le_bytes(e[12..16].try_into().unwrap()) as usize);
        res.extend(entry(3, i as u16 + 1, &ico[at..at + len]));
        group.extend(&e[..12]);
        group.extend((i as u16 + 1).to_le_bytes());
    }
    res.extend(entry(14, 1, &group));
    res.extend(entry(16, 1, &version()));
    let out = Path::new(&env::var("OUT_DIR").unwrap()).join("rlc.res");
    fs::write(&out, res).unwrap();
    println!("cargo:rustc-link-arg-bins={}", out.display());
}
fn pad(v: &mut Vec<u8>) { while v.len() % 4 != 0 { v.push(0) } }
fn entry(kind: u16, id: u16, data: &[u8]) -> Vec<u8> {
    let mut v = vec![];
    v.extend((data.len() as u32).to_le_bytes());
    v.extend(32u32.to_le_bytes());
    for w in [0xffff, kind, 0xffff, id] { v.extend(u16::to_le_bytes(w)) }
    v.extend(0u32.to_le_bytes());
    v.extend((if kind == 0 { 0u16 } else { 0x1030 }).to_le_bytes());
    v.extend((if kind == 0 { 0u16 } else { 0x409 }).to_le_bytes());
    v.extend([0; 8]);
    v.extend(data);
    pad(&mut v);
    v
}
fn wide(s: &str) -> Vec<u8> { s.encode_utf16().chain([0]).flat_map(u16::to_le_bytes).collect() }
/// Bloc d'une fiche de version : longueur, taille de la valeur, genre, clé, valeur, puis ses blocs.
fn block(key: &str, value: &[u8], text: bool, inner: &[Vec<u8>]) -> Vec<u8> {
    let mut v = vec![0, 0];
    v.extend(((if text { value.len() / 2 } else { value.len() }) as u16).to_le_bytes());
    v.extend((text as u16).to_le_bytes());
    v.extend(wide(key));
    pad(&mut v);
    v.extend(value);
    for i in inner { pad(&mut v); v.extend(i) }
    let n = (v.len() as u16).to_le_bytes();
    v[..2].copy_from_slice(&n);
    v
}
fn version() -> Vec<u8> {
    let s = env::var("CARGO_PKG_VERSION").unwrap();
    let p: Vec<u32> = s.split('.').map(|x| x.parse().unwrap_or(0)).collect();
    let (hi, lo) = (p[0] << 16 | p[1], p[2] << 16);
    let fixed: Vec<u8> = [0xfeef04bdu32, 0x10000, hi, lo, hi, lo, 0x3f, 0, 0x40004, 1, 0, 0, 0].iter().flat_map(|x| x.to_le_bytes()).collect();
    let l: Vec<Vec<u8>> = [("FileDescription", "RLC"), ("ProductName", "RLC"), ("CompanyName", "RLC"), ("FileVersion", &s), ("ProductVersion", &s), ("OriginalFilename", "rlc.exe")].iter().map(|(k, v)| block(k, &wide(v), true, &[])).collect();
    block("VS_VERSION_INFO", &fixed, false, &[block("StringFileInfo", &[], true, &[block("040904b0", &[], true, &l)]), block("VarFileInfo", &[], true, &[block("Translation", &[0x09, 0x04, 0xb0, 0x04], false, &[])])])
}

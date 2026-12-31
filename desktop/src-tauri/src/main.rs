// Desktop shell: the window loads the live game url straight from tauri.conf.json,
// so every deploy of the game reaches this app without shipping a new build.
#![cfg_attr(not(debug_assertions), windows_subsystem = "windows")]

fn main() {
    tauri::Builder::default()
        .run(tauri::generate_context!())
        .expect("error while running Cars3D");
}

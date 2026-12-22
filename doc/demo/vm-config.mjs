// The machine, described once: the browser, the snapshot and the tests must
// agree on it, or a saved state will not load.
export function config(file, base) {
  return {
    wasm_path: `${base}vendor/v86/v86.wasm`,
    memory_size: 384 * 1024 * 1024,
    vga_memory_size: 2 * 1024 * 1024,
    bios: file("vendor/bios/seabios.bin"),
    vga_bios: file("vendor/bios/vgabios.bin"),
    bzimage: file("vm/vmlinuz"),
    initrd: file("vm/initramfs"),
    cmdline: "console=ttyS0 quiet tsc=reliable mitigations=off random.trust_cpu=on rootfstype=ramfs",
    hda: { buffer: new ArrayBuffer(256 * 1024 * 1024) },
    disable_keyboard: true,
    disable_mouse: true,
    disable_speaker: true,
    autostart: true,
  };
}

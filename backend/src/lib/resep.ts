export interface ObatResep {
  barang_id?: number | null;
  nama?: string;
  jumlah?: string | number;
}

/** Jumlah yang sudah ditebus untuk tiap urutan obat pada resep, misalnya { "0": 2 }. */
export type JumlahDitebus = Record<string, number>;

export function jumlahPadaResep(obat: ObatResep): number {
  const angka = String(obat.jumlah ?? '1').match(/\d+/);
  return angka ? Number(angka[0]) : 1;
}

export function sisaPadaResep(daftar: ObatResep[], ditebus: JumlahDitebus): number[] {
  return daftar.map((o, i) => Math.max(0, jumlahPadaResep(o) - (ditebus[i] ?? 0)));
}

function cocok(obat: ObatResep, barangId: number, namaBarang: string): boolean {
  if (obat.barang_id && Number(obat.barang_id) === barangId) return true;
  const namaResep = String(obat.nama ?? '').trim().toLowerCase();
  const nama = namaBarang.trim().toLowerCase();
  return namaResep.length > 0 && (nama.includes(namaResep) || namaResep.includes(nama));
}

/**
 * KF-125: mengurangkan barang yang dijual dari sisa resep.
 * Hasilnya null bila barang wajib resep tidak ada pada resep atau melebihi sisanya.
 */
export function tebusResep(
  daftar: ObatResep[],
  ditebus: JumlahDitebus,
  dijual: Array<{ barangId: number; namaBarang: string; jumlah: number; wajibResep: boolean }>,
): { ditebus: JumlahDitebus; selesai: boolean } | null {
  const baru = { ...ditebus };
  for (const b of dijual) {
    let perlu = b.jumlah;
    daftar.forEach((o, i) => {
      if (perlu === 0 || !cocok(o, b.barangId, b.namaBarang)) return;
      const ambil = Math.min(perlu, jumlahPadaResep(o) - (baru[i] ?? 0));
      if (ambil <= 0) return;
      baru[i] = (baru[i] ?? 0) + ambil;
      perlu -= ambil;
    });
    if (b.wajibResep && perlu > 0) return null;
  }
  return { ditebus: baru, selesai: sisaPadaResep(daftar, baru).every((n) => n === 0) };
}

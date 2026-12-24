import { afterAll, afterEach, beforeAll, beforeEach, describe, expect, it } from 'vitest';
import type { FastifyInstance } from 'fastify';
import { getMigratorPool, tutupSemuaPool } from '../../src/db/pool.js';
import { Jam } from '../../src/lib/jam.js';
import { bangunServer } from '../../src/server.js';
import { siapkanApotekUji, unggahFoto, type ApotekUji } from '../bantu/apotekUji.js';

// KF-124: keputusan resep oleh apoteker
describe('KF-124: keputusan resep oleh apoteker', () => {
  let app: FastifyInstance;
  let uji: ApotekUji;

  beforeAll(async () => {
    app = await bangunServer();
  });
  beforeEach(async () => {
    Jam.atur('2026-12-23T10:15:00+07:00');
    uji = await siapkanApotekUji(app);
  });
  afterEach(() => Jam.reset());
  afterAll(async () => {
    await app.close();
    await tutupSemuaPool();
  });

  const obat = [{ nama: 'Amoxicillin 500 mg', dosis: '3x1', jumlah: '15 strip' }];

  async function kasirKirimResep(): Promise<number> {
    const foto = await unggahFoto(app, uji.token.kasir, 'resep');
    const r = await uji.kirim('kasir', 'POST', '/resep-terverifikasi/terima', {
      nama_pasien: 'Ibu Sari',
      lampiran_id: foto,
    });
    expect(r.statusCode).toBe(201);
    expect(r.json().data.status).toBe('menunggu_verifikasi');
    return r.json().data.id as number;
  }

  it('menyimpan persetujuan, nama apoteker, dan waktunya', async () => {
    const id = await kasirKirimResep();

    const r = await uji.kirim('apoteker', 'POST', '/resep-terverifikasi', {
      resep_masuk_id: id,
      nama_dokter: 'dr. Contoh',
      nama_pasien: 'Ibu Sari',
      daftar_obat: obat,
    });
    expect(r.statusCode).toBe(201);

    const [simpanan] = await uji.baca<{ status: string; apoteker: string; waktu: Date }>(
      `SELECT r.status, p.username AS apoteker, r.diverifikasi_pada AS waktu
       FROM resep_terverifikasi r JOIN pengguna p ON p.id = r.diverifikasi_oleh WHERE r.id = $1`,
      [id],
    );
    expect(simpanan).toMatchObject({ status: 'siap_ditebus', apoteker: 'apoteker1' });
    expect(Jam.keIsoWib(simpanan!.waktu)).toBe('2026-12-23T10:15:00.000+07:00');
  });

  it('menyimpan penolakan beserta alasannya', async () => {
    const id = await kasirKirimResep();

    const r = await uji.kirim('apoteker', 'POST', '/resep-terverifikasi/tolak', {
      resep_masuk_id: id,
      nama_pasien: 'Ibu Sari',
      alasan_penolakan: 'Tanda tangan dokter tidak ada',
    });
    expect(r.statusCode).toBe(201);

    const [simpanan] = await uji.baca<{ status: string; apoteker: string; alasan_penolakan: string }>(
      `SELECT r.status, p.username AS apoteker, r.alasan_penolakan
       FROM resep_terverifikasi r JOIN pengguna p ON p.id = r.diverifikasi_oleh WHERE r.id = $1`,
      [id],
    );
    expect(simpanan).toEqual({
      status: 'ditolak',
      apoteker: 'apoteker1',
      alasan_penolakan: 'Tanda tangan dokter tidak ada',
    });
  });

  it('resep yang sudah diputuskan tidak dapat diputuskan lagi', async () => {
    const id = await kasirKirimResep();
    const putuskan = () =>
      uji.kirim('apoteker', 'POST', '/resep-terverifikasi', {
        resep_masuk_id: id,
        nama_dokter: 'dr. Contoh',
        nama_pasien: 'Ibu Sari',
        daftar_obat: obat,
      });
    expect((await putuskan()).statusCode).toBe(201);
    expect((await putuskan()).statusCode).toBe(409);
  });

  it('apoteker menerima pemberitahuan resep masuk, kasir menerima keputusannya', async () => {
    const id = await kasirKirimResep();
    const kotakApoteker = await uji.kirim('apoteker', 'GET', '/notifikasi');
    expect(kotakApoteker.json().data.map((n: { jenis: string }) => n.jenis)).toEqual(['resep_masuk']);

    await uji.kirim('apoteker', 'POST', '/resep-terverifikasi', {
      resep_masuk_id: id,
      nama_dokter: 'dr. Contoh',
      nama_pasien: 'Ibu Sari',
      daftar_obat: obat,
    });
    const kotakKasir = await uji.kirim('kasir', 'GET', '/notifikasi');
    expect(kotakKasir.json().data.map((n: { jenis: string }) => n.jenis)).toEqual(['resep_siap']);
  });

  it('resep tetap tersimpan bila notifikasinya gagal, dan kegagalannya tercatat', async () => {
    const id = await kasirKirimResep();
    await getMigratorPool().query(
      `CREATE FUNCTION uji_gagal_notif() RETURNS trigger LANGUAGE plpgsql AS $$ BEGIN RAISE EXCEPTION 'notifikasi sengaja gagal'; END $$;
       CREATE TRIGGER uji_gagal_notif BEFORE INSERT ON notifikasi FOR EACH ROW EXECUTE FUNCTION uji_gagal_notif();`,
    );
    try {
      const r = await uji.kirim('apoteker', 'POST', '/resep-terverifikasi', {
        resep_masuk_id: id,
        nama_dokter: 'dr. Contoh',
        nama_pasien: 'Ibu Sari',
        daftar_obat: obat,
      });
      expect(r.statusCode).toBe(201);
    } finally {
      await getMigratorPool().query(
        `DROP TRIGGER uji_gagal_notif ON notifikasi; DROP FUNCTION uji_gagal_notif();`,
      );
    }
    expect(await uji.baca(`SELECT status FROM resep_terverifikasi WHERE id = $1`, [id])).toEqual([
      { status: 'siap_ditebus' },
    ]);
    expect(
      await uji.baca(`SELECT hasil FROM jejak_audit WHERE aksi = 'notifikasi.kirim'`),
    ).toEqual([{ hasil: 'gagal' }]);
  });
});

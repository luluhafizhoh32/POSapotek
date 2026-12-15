import type { FastifyInstance } from 'fastify';
import { autentikasi, izinkanPeran } from '../../lib/authMiddleware.js';
import { validasiZod } from '../../lib/validasi.js';
import {
  kartuStokLayanan,
  laporanKepatuhanFefoLayanan,
  periksaIntegritasStokLayanan,
  skemaQueryKartuStok,
  skemaQueryKepatuhanFefo,
} from './layanan.js';

export async function ruteStok(app: FastifyInstance) {
  const peranStok = [autentikasi, izinkanPeran(['pemilik', 'staf_gudang', 'apa'])];
  const peranKepatuhan = [autentikasi, izinkanPeran(['pemilik', 'apa'])];

  app.get('/stok/integritas', { preHandler: peranStok }, async (req, reply) => {
    const data = await periksaIntegritasStokLayanan(req.pengguna!.apotekId);
    return reply.status(200).send({ data });
  });

  app.get('/kartu-stok', { preHandler: peranStok }, async (req, reply) => {
    const q = validasiZod(skemaQueryKartuStok, req.query);
    const data = await kartuStokLayanan(req.pengguna!.apotekId, q);
    return reply.status(200).send({ data });
  });

  app.get('/laporan/kepatuhan-fefo', { preHandler: peranKepatuhan }, async (req, reply) => {
    const q = validasiZod(skemaQueryKepatuhanFefo, req.query);
    const data = await laporanKepatuhanFefoLayanan(req.pengguna!.apotekId, q);
    return reply.status(200).send({ data });
  });
}

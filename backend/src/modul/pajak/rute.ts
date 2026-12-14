import type { FastifyInstance } from 'fastify';
import { autentikasi, izinkanPeran } from '../../lib/authMiddleware.js';
import { validasiZod } from '../../lib/validasi.js';
import {
  daftarTarifPajakLayanan,
  hapusTarifPajakLayanan,
  jurnalPphFinalLayanan,
  kembalikanTarifBawaanLayanan,
  kompensasiPpnLayanan,
  laporanPajakLayanan,
  skemaIdTarif,
  skemaPeriodePajak,
  skemaTarifPajak,
  tambahTarifPajakLayanan,
  ubahTarifPajakLayanan,
} from './layanan.js';

export async function rutePajak(app: FastifyInstance): Promise<void> {
  app.get(
    '/laporan-pajak',
    { preHandler: [autentikasi, izinkanPeran(['pemilik'])] },
    async (request, reply) => {
      const q = validasiZod(skemaPeriodePajak, request.query ?? {});
      const data = await laporanPajakLayanan(request.pengguna!.apotekId, q.periode);
      return reply.status(200).send({ data });
    },
  );

  app.post(
    '/laporan-pajak/kompensasi',
    { preHandler: [autentikasi, izinkanPeran(['pemilik'])] },
    async (request, reply) => {
      const body = validasiZod(skemaPeriodePajak, request.body ?? {});
      const data = await kompensasiPpnLayanan(request.pengguna!, body.periode);
      return reply.status(201).send({ data });
    },
  );

  app.post(
    '/laporan-pajak/pph-final',
    { preHandler: [autentikasi, izinkanPeran(['pemilik'])] },
    async (request, reply) => {
      const body = validasiZod(skemaPeriodePajak, request.body ?? {});
      const data = await jurnalPphFinalLayanan(request.pengguna!, body.periode);
      return reply.status(201).send({ data });
    },
  );

  app.get(
    '/tarif-pajak',
    { preHandler: [autentikasi, izinkanPeran(['pemilik', 'kasir', 'staf_gudang', 'apa'])] },
    async (request, reply) => {
      const data = await daftarTarifPajakLayanan(request.pengguna!.apotekId);
      return reply.status(200).send({ data });
    },
  );

  app.post(
    '/tarif-pajak',
    { preHandler: [autentikasi, izinkanPeran(['pemilik'])] },
    async (request, reply) => {
      const body = validasiZod(skemaTarifPajak, request.body ?? {});
      const data = await tambahTarifPajakLayanan(request.pengguna!, body);
      return reply.status(201).send({ data });
    },
  );

  app.put(
    '/tarif-pajak/:id',
    { preHandler: [autentikasi, izinkanPeran(['pemilik'])] },
    async (request, reply) => {
      const { id } = validasiZod(skemaIdTarif, request.params);
      const body = validasiZod(skemaTarifPajak, request.body ?? {});
      const data = await ubahTarifPajakLayanan(request.pengguna!, id, body);
      return reply.status(200).send({ data });
    },
  );

  app.delete(
    '/tarif-pajak/:id',
    { preHandler: [autentikasi, izinkanPeran(['pemilik'])] },
    async (request, reply) => {
      const { id } = validasiZod(skemaIdTarif, request.params);
      const data = await hapusTarifPajakLayanan(request.pengguna!, id);
      return reply.status(200).send({ data });
    },
  );

  app.post(
    '/tarif-pajak/kembalikan-bawaan',
    { preHandler: [autentikasi, izinkanPeran(['pemilik'])] },
    async (request, reply) => {
      const data = await kembalikanTarifBawaanLayanan(request.pengguna!);
      return reply.status(201).send({ data });
    },
  );
}

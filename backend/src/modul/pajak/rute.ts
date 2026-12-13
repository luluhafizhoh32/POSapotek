import type { FastifyInstance } from 'fastify';
import { autentikasi, izinkanPeran } from '../../lib/authMiddleware.js';
import { validasiZod } from '../../lib/validasi.js';
import {
  jurnalPphFinalLayanan,
  kompensasiPpnLayanan,
  laporanPajakLayanan,
  skemaPeriodePajak,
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
}

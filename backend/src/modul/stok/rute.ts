import type { FastifyInstance } from 'fastify';
import { autentikasi, izinkanPeran } from '../../lib/authMiddleware.js';
import { periksaIntegritasStokLayanan } from './layanan.js';

export async function ruteStok(app: FastifyInstance) {
  app.get(
    '/stok/integritas',
    { preHandler: [autentikasi, izinkanPeran(['pemilik', 'staf_gudang', 'apa'])] },
    async (req, reply) => {
      const data = await periksaIntegritasStokLayanan(req.pengguna!.apotekId);
      return reply.status(200).send({ data });
    },
  );
}

import Fastify, { type FastifyInstance } from 'fastify';
import cors from '@fastify/cors';
import helmet from '@fastify/helmet';
import rateLimit from '@fastify/rate-limit';
import swagger from '@fastify/swagger';
import swaggerUi from '@fastify/swagger-ui';
import multipart from '@fastify/multipart';
import { fileURLToPath } from 'node:url';
import path from 'node:path';
import { getEnv } from './config/env.js';
import { getPool, tutupSemuaPool } from './db/pool.js';
import { GalatAplikasi } from './lib/galat.js';
import { ruteAuth } from './modul/auth/rute.js';
import { rutePengguna } from './modul/pengguna/rute.js';
import { rutePengaturan } from './modul/pengaturan/rute.js';
import { ruteNotifikasi } from './modul/notifikasi/rute.js';
import { rutePantau } from './modul/pantau/rute.js';
import { ruteRingkasan } from './modul/ringkasan/rute.js';
import { rutePemasok } from './modul/pemasok/rute.js';
import { ruteBarang } from './modul/barang/rute.js';
import { ruteLampiran } from './modul/lampiran/rute.js';
import { ruteAkuntansi } from './modul/akuntansi/rute.js';
import { rutePembayaran } from './modul/pembayaran/rute.js';
import { rutePenjualan } from './modul/penjualan/rute.js';
import { rutePenerimaan } from './modul/penerimaan/rute.js';
import { ruteOpname } from './modul/opname/rute.js';
import { rutePengajuan } from './modul/pengajuan/rute.js';
import { ruteNearExpired } from './modul/nearExpired/rute.js';
import { ruteLaporan } from './modul/laporan/rute.js';
import { ruteAudit } from './modul/audit/rute.js';
import { ruteAi } from './modul/ai/rute.js';
import { ruteOperasionalV2 } from './modul/operasionalV2/rute.js';
import { ruteKeuanganLanjutan } from './modul/keuanganLanjutan/rute.js';
import { rutePajak } from './modul/pajak/rute.js';
import { ruteImpor } from './modul/impor/rute.js';
import { ruteStok } from './modul/stok/rute.js';

export async function bangunServer(): Promise<FastifyInstance> {
  const env = getEnv();

  const app = Fastify({
    bodyLimit: 10 * 1024 * 1024, // 10 MB untuk impor data lokal .pharmapos
    logger: {
      level: env.NODE_ENV === 'test' ? 'silent' : 'info',
      redact: {
        paths: [
          'req.headers.authorization',
          '*.kata_sandi',
          '*.kata_sandi_lama',
          '*.kata_sandi_baru',
          '*.kata_sandi_awal',
          '*.token',
          '*.token_akses',
          '*.token_segar',
        ],
        censor: '[DIRAHASIAKAN]',
      },
    },
  });

  await app.register(helmet, { contentSecurityPolicy: false });

  await app.register(cors, {
    origin: true,
    methods: ['GET', 'POST', 'PUT', 'DELETE', 'OPTIONS'],
    allowedHeaders: ['Content-Type', 'Authorization', 'Idempotency-Key', 'X-Signature'],
    exposedHeaders: ['Idempotent-Replay', 'Content-Disposition'],
  });

  await app.register(rateLimit, {
    max: 300,
    timeWindow: '1 minute',
    errorResponseBuilder: () => new GalatAplikasi('TERLALU_BANYAK_PERMINTAAN'),
  });

  await app.register(multipart, {
    limits: {
      fileSize: 5 * 1024 * 1024, // 5 MB untuk lampiran
      files: 1,
    },
  });

  await app.register(swagger, {
    openapi: {
      info: {
        title: 'API PharmaPOS',
        description: 'Dokumentasi REST API sistem kasir dan stok apotek.',
        version: '1.0.0',
      },
      components: {
        securitySchemes: {
          bearerAuth: {
            type: 'http',
            scheme: 'bearer',
            bearerFormat: 'JWT',
          },
        },
      },
    },
  });

  await app.register(swaggerUi, {
    routePrefix: '/dokumentasi',
  });

  app.setErrorHandler((error, _request, reply) => {
    if (error instanceof GalatAplikasi) {
      return reply.status(error.status).send(error.keJson());
    }
    const fastifyErr = error as { statusCode?: number; code?: string };
    if (fastifyErr.statusCode === 429) {
      const g = new GalatAplikasi('TERLALU_BANYAK_PERMINTAAN');
      return reply.status(g.status).send(g.keJson());
    }
    if (fastifyErr.statusCode === 400 || fastifyErr.code === 'FST_ERR_CTP_INVALID_JSON_BODY') {
      const g = new GalatAplikasi('VALIDASI_GAGAL');
      return reply.status(g.status).send(g.keJson());
    }
    app.log.error(error);
    const internal = new GalatAplikasi('GALAT_INTERNAL');
    return reply.status(500).send(internal.keJson());
  });

  app.setNotFoundHandler((_request, reply) => {
    const g = new GalatAplikasi('TIDAK_DITEMUKAN');
    return reply.status(404).send(g.keJson());
  });

  // === Rute /api/v1 ===
  app.register(
    async (api) => {
      api.get('/kesehatan', async (_req, reply) => {
        try {
          await getPool().query('SELECT 1');
          return reply.status(200).send({
            data: { status: 'ok', basis_data: 'ok' },
          });
        } catch {
          return reply.status(503).send({
            data: { status: 'galat', basis_data: 'galat' },
          });
        }
      });

      await api.register(ruteAuth);
      await api.register(rutePengguna);
      await api.register(rutePengaturan);
      await api.register(ruteNotifikasi);
      await api.register(rutePantau);
      await api.register(ruteRingkasan);
      await api.register(rutePemasok);
      await api.register(ruteBarang);
      await api.register(ruteLampiran);
      await api.register(ruteAkuntansi);
      await api.register(rutePembayaran);
      await api.register(rutePenjualan);
      await api.register(rutePenerimaan);
      await api.register(ruteOpname);
      await api.register(rutePengajuan);
      await api.register(ruteNearExpired);
      await api.register(ruteLaporan);
      await api.register(ruteAudit);
      await api.register(ruteAi);
      await api.register(ruteOperasionalV2);
      await api.register(ruteKeuanganLanjutan);
      await api.register(rutePajak);
      await api.register(ruteImpor);
      await api.register(ruteStok);
    },
    { prefix: '/api/v1' },
  );

  return app;
}

const isMain = process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url);
if (isMain) {
  const env = getEnv();
  const app = await bangunServer();

  const tutup = async () => {
    await app.close();
    await tutupSemuaPool();
    process.exit(0);
  };
  process.on('SIGINT', tutup);
  process.on('SIGTERM', tutup);

  await app.listen({ port: env.PORT, host: '0.0.0.0' });
}

// Escenario: ciclo de vida completo de un viaje de M6 (el mismo script para G5 y G12).
//
//   crear (M5, rol SYSTEM) -> arribo (conductor) -> inicio con QR (conductor) -> fin (conductor)
//   ...o, en ~15% de los casos, cancelación del cliente tras el arribo.
//
// Modos de autenticación:
//   AUTH_MODE=hs256  G5: firma HS256 con JWT_SECRETO.
//   AUTH_MODE=demo   G12: tokens rápidos `SYSTEM:<id>`, `DRIVER:<id>`, `CLIENT:<id>`.
//   AUTH_MODE=token  Cualquier servicio: usa TOKEN_SYSTEM/DRIVER/CLIENT y FIXED_*_ID.
//
// Modos de QR:
//   M8_MODE=none/mock  Usa `QR-<tripId>` (servicio con QR simulado o mock).
//   M8_MODE=real       Genera el QR en M8 antes de iniciar el viaje.
//
// Decisiones de diseño:
//  - CADA ITERACIÓN usa un cliente y un conductor nuevos en hs256/demo. Los servicios limitan los
//    pedidos por usuario (120/min); si un VU repitiera siempre el mismo conductor, mediríamos el
//    limitador y no el servicio.
//  - POST /trips es del rol SYSTEM (M5), con un límite propio (1200/min por usuario). Se reparten los
//    VUs entre varios SYSTEM distintos (m5-despacho-1..N) para no toparlo; N crece con la carga.
//  - Las requests se agrupan por `name` (ruta con :id) para no crear una serie por cada viaje.
import http from 'k6/http';
import crypto from 'k6/crypto';
import encoding from 'k6/encoding';
import { check, sleep } from 'k6';
import { Counter } from 'k6/metrics';

const BASE_URL = __ENV.BASE_URL || 'http://localhost:3000';
const BASE_PATH = __ENV.BASE_PATH || '';
const VUS = Number(__ENV.VUS || 50);
const RAMPA = __ENV.RAMPA || '1m';
const DURACION = __ENV.DURACION || '5m';
const JWT_SECRETO = __ENV.JWT_SECRETO || 'secreto-de-desarrollo-cambiar-en-entornos-compartidos';
const PORCENTAJE_CANCELACION = Number(__ENV.PORCENTAJE_CANCELACION || 15);
const LEER_PORCENTAJE = Number(__ENV.LEER_PORCENTAJE || 20);
const AUTH_MODE = (__ENV.AUTH_MODE || 'hs256').toLowerCase();
const M8_MODE = (__ENV.M8_MODE || 'none').toLowerCase();
const M8_BASE_URL = __ENV.M8_BASE_URL || 'http://localhost:3098';
const M8_GENERATE_PATH = __ENV.M8_GENERATE_PATH || '/api/v1/documents/qr/generate';
const M8_AUTH_HEADER = __ENV.M8_AUTH_HEADER || '';
const TOKEN_SYSTEM = __ENV.TOKEN_SYSTEM || '';
const TOKEN_DRIVER = __ENV.TOKEN_DRIVER || '';
const TOKEN_CLIENT = __ENV.TOKEN_CLIENT || '';
const FIXED_DRIVER_ID = __ENV.FIXED_DRIVER_ID || '';
const FIXED_CLIENT_ID = __ENV.FIXED_CLIENT_ID || '';
// Cada SYSTEM aguanta ~1200 altas/min (~20/s) y cada VU hace ~0,5 altas/s: 1 SYSTEM cada 20 VUs, con margen.
const SYSTEM_TOKENS = AUTH_MODE === 'token' ? 1 : Number(__ENV.SYSTEM_TOKENS || Math.ceil(VUS / 20) + 2);

if (!['hs256', 'demo', 'token'].includes(AUTH_MODE)) {
  throw new Error(`AUTH_MODE inválido: ${AUTH_MODE}. Usar hs256, demo o token.`);
}
if (!['none', 'mock', 'real'].includes(M8_MODE)) {
  throw new Error(`M8_MODE inválido: ${M8_MODE}. Usar none, mock o real.`);
}
if (AUTH_MODE === 'token' && (!TOKEN_SYSTEM || !TOKEN_DRIVER || !TOKEN_CLIENT || !FIXED_DRIVER_ID || !FIXED_CLIENT_ID)) {
  throw new Error('AUTH_MODE=token requiere TOKEN_SYSTEM, TOKEN_DRIVER, TOKEN_CLIENT, FIXED_DRIVER_ID y FIXED_CLIENT_ID.');
}

export const options = {
  scenarios: {
    ciclo_de_viaje: {
      executor: 'ramping-vus',
      startVUs: 0,
      stages: [
        { duration: RAMPA, target: VUS }, // subida progresiva
        { duration: DURACION, target: VUS }, // régimen
        { duration: '20s', target: 0 }, // bajada
      ],
      gracefulRampDown: '15s',
    },
  },
  thresholds: {
    // Sólo para marcar la corrida: el enunciado NO exige umbrales a 1000 VUs, se mide y se analiza.
    http_req_failed: ['rate<0.05'],
    http_req_duration: ['p(95)<1500'],
  },
  summaryTrendStats: ['avg', 'min', 'med', 'p(90)', 'p(95)', 'p(99)', 'max'],
};

const viajesCompletados = new Counter('m6_viajes_completados');
const viajesCancelados = new Counter('m6_viajes_cancelados');
const ciclosFallidos = new Counter('m6_ciclos_fallidos');
const http429 = new Counter('m6_http_429');
const http5xx = new Counter('m6_http_5xx');
const lecturas = new Counter('m6_lecturas');

// ---------- utilidades ----------
function uuid() {
  return 'xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx'.replace(/[xy]/g, (c) => {
    const r = (Math.random() * 16) | 0;
    return (c === 'x' ? r : (r & 0x3) | 0x8).toString(16);
  });
}

function jwt(sub, role) {
  const b64 = (o) => encoding.b64encode(JSON.stringify(o), 'rawurl');
  const ahora = Math.floor(Date.now() / 1000);
  const cuerpo = `${b64({ alg: 'HS256', typ: 'JWT' })}.${b64({ sub, role, iat: ahora, exp: ahora + 8 * 3600 })}`;
  return `${cuerpo}.${crypto.hmac('sha256', JWT_SECRETO, cuerpo, 'base64rawurl')}`;
}

function tokenPara(sub, role) {
  if (AUTH_MODE === 'hs256') return jwt(sub, role);
  if (AUTH_MODE === 'demo') return `${role}:${sub}`;
  if (role === 'SYSTEM') return TOKEN_SYSTEM;
  if (role === 'DRIVER') return TOKEN_DRIVER;
  if (role === 'CLIENT') return TOKEN_CLIENT;
  throw new Error(`Rol sin token configurado: ${role}`);
}

function url(ruta) {
  return `${BASE_URL}${BASE_PATH}${ruta}`;
}

function llamar(ruta, nombre, token, cuerpo, metodo = 'POST') {
  const res = http.request(metodo, url(ruta), cuerpo === undefined ? null : JSON.stringify(cuerpo), {
    headers: { Authorization: `Bearer ${token}`, 'Content-Type': 'application/json' },
    tags: { name: nombre },
  });
  if (res.status === 429) http429.add(1);
  if (res.status >= 500) http5xx.add(1);
  return res;
}

function generarQr(tripId, clienteId) {
  if (M8_MODE === 'none' || M8_MODE === 'mock') return `QR-${tripId}`;
  const headers = { 'Content-Type': 'application/json' };
  if (M8_AUTH_HEADER) headers.Authorization = M8_AUTH_HEADER;
  const res = http.post(
    `${M8_BASE_URL}${M8_GENERATE_PATH}`,
    JSON.stringify({ tripId, passengerId: clienteId, ttlSeconds: 600 }),
    { headers, tags: { name: 'POST M8 /documents/qr/generate' } },
  );
  if (!check(res, { 'generar QR M8: 200/201': (r) => r.status === 200 || r.status === 201 })) {
    if (res.status === 429) http429.add(1);
    if (res.status >= 500) http5xx.add(1);
    return null;
  }
  return res.json('token');
}

// ---------- ejecución ----------
export function setup() {
  const sistemas = [];
  for (let i = 1; i <= SYSTEM_TOKENS; i++) sistemas.push(tokenPara(`m5-despacho-${i}`, 'SYSTEM'));
  return { sistemas };
}

export default function (datos) {
  const tokenSistema = datos.sistemas[__VU % datos.sistemas.length];
  const clienteId = AUTH_MODE === 'token' ? FIXED_CLIENT_ID : uuid();
  const conductorId = AUTH_MODE === 'token' ? FIXED_DRIVER_ID : uuid();
  const tokenConductor = tokenPara(conductorId, 'DRIVER');
  const tokenCliente = tokenPara(clienteId, 'CLIENT');

  // 1. M5 crea el viaje
  const alta = llamar('/trips', 'POST /trips', tokenSistema, {
    requestId: uuid(),
    clientId: clienteId,
    driverId: conductorId,
    vehicleId: uuid(),
    vehicleType: Math.random() < 0.7 ? 'AUTO' : 'MOTO',
    originLatitude: -27.4511,
    originLongitude: -58.9867,
    destinationLatitude: -27.4698,
    destinationLongitude: -58.8306,
  });
  if (!check(alta, { 'crear viaje: 201': (r) => r.status === 201 })) {
    ciclosFallidos.add(1);
    return;
  }
  const id = alta.json('id');
  sleep(0.2 + Math.random() * 0.3);

  // 2. el conductor llega al punto de retiro
  const arribo = llamar(`/trips/${id}/arrived`, 'POST /trips/:id/arrived', tokenConductor, {});
  if (!check(arribo, { 'arribo: 200': (r) => r.status === 200 })) {
    ciclosFallidos.add(1);
    return;
  }
  sleep(0.2 + Math.random() * 0.3);

  // 3a. algunos clientes cancelan
  if (Math.random() * 100 < PORCENTAJE_CANCELACION) {
    const cancelacion = llamar(`/trips/${id}/cancel`, 'POST /trips/:id/cancel', tokenCliente, {
      reason: 'CHANGE_OF_PLANS',
    });
    if (check(cancelacion, { 'cancelar: 200': (r) => r.status === 200 })) viajesCancelados.add(1);
    else ciclosFallidos.add(1);
    return;
  }

  // 3b. el resto: inicio con QR y fin
  const qr = generarQr(id, clienteId);
  if (!qr) {
    ciclosFallidos.add(1);
    return;
  }
  const inicio = llamar(`/trips/${id}/start`, 'POST /trips/:id/start', tokenConductor, { verificationToken: qr });
  if (!check(inicio, { 'inicio: 200': (r) => r.status === 200 })) {
    ciclosFallidos.add(1);
    return;
  }
  sleep(0.3 + Math.random() * 0.5);

  const fin = llamar(`/trips/${id}/complete`, 'POST /trips/:id/complete', tokenConductor, {
    distanceKm: Math.round((2 + Math.random() * 10) * 10) / 10,
  });
  if (!check(fin, { 'finalizar: 200': (r) => r.status === 200 })) {
    ciclosFallidos.add(1);
    return;
  }
  viajesCompletados.add(1);

  // 4. una parte de las iteraciones completadas consulta el viaje y su historial
  if (Math.random() * 100 < LEER_PORCENTAJE) {
    llamar(`/trips/${id}`, 'GET /trips/:id', tokenConductor, undefined, 'GET');
    llamar(`/trips/${id}/history`, 'GET /trips/:id/history', tokenConductor, undefined, 'GET');
    lecturas.add(1);
  }
}

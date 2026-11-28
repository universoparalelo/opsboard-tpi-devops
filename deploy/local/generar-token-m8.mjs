#!/usr/bin/env node
// Genera el JWT de servicio que G5 envía al M8 del G10.
// El M8 solo decodifica el payload y valida `rol` y `exp`: no verifica la firma.
// No usar este token en un entorno real.
const b64 = (obj) => Buffer.from(JSON.stringify(obj)).toString('base64url');
const ahora = Math.floor(Date.now() / 1000);
const header = b64({ alg: 'HS256', typ: 'JWT' });
const payload = b64({
  sub: 'm6-local',
  rol: 'SERVICIO',
  iat: ahora,
  exp: Math.floor(new Date('2036-01-01T00:00:00Z').getTime() / 1000),
});
console.log(`${header}.${payload}.firma-local`);

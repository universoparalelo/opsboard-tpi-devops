#!/bin/sh
# Una base y un usuario por modulo (cada modulo es dueño de sus datos, RNF-05).
set -e
crear() { # $1=usuario  $2=base  $3=password
  psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d postgres <<SQL
CREATE ROLE $1 LOGIN PASSWORD '$3';
CREATE DATABASE $2 OWNER $1;
SQL
}
crear m2 m2 "$PG_PASS_M2"
crear m3 m3 "$PG_PASS_M3"
crear m4 m4db "$PG_PASS_M4"
crear m6 m6_viajes "$PG_PASS_M6"
crear m8 m8_db "$PG_PASS_M8"
crear m9 m9 "$PG_PASS_M9"
crear keycloak keycloak "$PG_PASS_KC"
# M9 trae su esquema en un SQL (no lo crea la imagen).
if [ -f /schemas/m9.sql ]; then psql -v ON_ERROR_STOP=1 -U m9 -d m9 -f /schemas/m9.sql; fi

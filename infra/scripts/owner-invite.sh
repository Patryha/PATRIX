#!/usr/bin/env bash
# Zaproszenie do panelu PATRIX bez hasła w historii powłoki (DEPLOYMENT.md, „Pierwsze uruchomienie”).
#   owner-invite.sh adres@firma.pl          tworzy zaproszenie (albo używa istniejącego) i wypisuje link
#   owner-invite.sh adres@firma.pl --hex    dodatkowo token w zapisie szesnastkowym (do przepisania z konsoli VNC)
# Rolę nadaje się po ustawieniu hasła: docker compose exec backend npx medusa exec ./src/scripts/grant-role.js <e-mail> owner
set -euo pipefail
cd "$(dirname "$0")/.."

email="${1:?Podaj adres e-mail}"
api="$({ grep -E '^API_DOMAIN=' .env || true; } | tail -1 | cut -d= -f2-)"
[ -n "$api" ] || { echo "Brak API_DOMAIN w infra/.env" >&2; exit 1; }

token_from_db() {
  # Zmienne psql działają tylko dla zapytań ze standardowego wejścia (nie dla -c).
  echo "select token from invite where email = :'email' and deleted_at is null and accepted = false order by created_at desc limit 1;" |
    docker compose exec -T postgres psql -U patrix -d patrix -tA -v email="$email"
}

token="$(token_from_db)"
if [ -z "$token" ]; then
  docker compose exec -T backend npx medusa user -e "$email" --invite > /dev/null
  token="$(token_from_db)"
fi
[ -n "$token" ] || { echo "Nie udało się utworzyć zaproszenia dla $email" >&2; exit 1; }

echo "Link (ważny ograniczony czas): https://$api/app/invite?token=$token"
if [ "${2:-}" = --hex ]; then
  echo "Token szesnastkowo (wiersze po 32 znaki):"
  printf '%s' "$token" | od -An -tx1 -v | tr -d ' \n' | fold -w 32 | nl -w2 -s': '
fi

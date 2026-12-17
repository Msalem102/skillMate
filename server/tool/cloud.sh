#!/bin/sh
# Render only the production SQL. Demo accounts and auth shims are excluded.
set -eu
cd "$(dirname "$0")/../sql"
printf 'begin;\n'
cat 10_data.sql 20_wallet.sql 30_deals.sql 35_hold_reviews.sql 40_api.sql
printf '\ncommit;\n'

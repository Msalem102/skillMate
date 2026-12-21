#!/bin/sh
# Render only the production SQL. Demo accounts and auth shims are excluded.
set -eu
cd "$(dirname "$0")/../sql"
printf 'begin;\n'
cat 10_data.sql 11_upgrades.sql 12_accounts.sql 13_sync.sql 14_profile_photos.sql 15_deadlines.sql 16_rules.sql 17_samples.sql \
    20_wallet.sql 30_deals.sql 35_hold_reviews.sql 36_moderation.sql 38_pages.sql 40_api.sql
printf '\ncommit;\n'

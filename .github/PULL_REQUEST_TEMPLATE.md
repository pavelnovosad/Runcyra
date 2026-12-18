## Summary

<!-- Briefly describe what this PR changes and why. -->

## Verification Checklist

- [ ] Backend: `cd backend && npm run lint && npm run typecheck && NODE_ENV=test npm test`
- [ ] Lambda: `python3 -m unittest discover -s infrastructure/aws-terraform/lambda -p "test_*.py" -v`
- [ ] Flutter: `flutter analyze && dart format --output=none --set-exit-if-changed lib/ test/ && flutter test`
- [ ] Assets & Unity: `python3 scripts/check_asset_hygiene.py && python3 scripts/audit_unity_scripts.py --check`

## Security & CI Impact

- [ ] No hardcoded secrets or client-bundled keys added
- [ ] GitHub Actions pinned to 40-char commit SHAs with least-privilege permissions

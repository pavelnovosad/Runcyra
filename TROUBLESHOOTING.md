# RUNCYRA Troubleshooting Guide

This guide describes diagnostic procedures to identify and resolve operational errors in the Runcyra backend and client applications.

---

## 1. Operational Error Classifications

The backend classifies database and network exceptions into explicit codes:

### `DB_CONNECTION_FAILURE`
- **Definition**: The backend is unable to connect to the PostgreSQL host.
- **Diagnostics**:
  - Run `ping` or `nc -zv` to verify RDS host accessibility:
    ```bash
    nc -zv runcyra-postgres-production.eu-west-1.rds.amazonaws.com 5432
    ```
  - Verify that your IP is whitelisted in AWS Security Group rules.

### `DB_QUERY_TIMEOUT`
- **Definition**: A database query took longer than the allocated execution budget.
- **Diagnostics**:
  - Check the weekly stability audit report for slow query latency trends:
    ```bash
    cat backend/stability_audit_report.json
    ```
  - Consider adding indexes on frequently queried search columns.

### `STRAVA_API_FAILURE`
- **Definition**: Authentication or rate limit issues with the Strava API.
- **Diagnostics**:
  - Review response statuses:
    - `429`: Rate limit reached. Wait for the quota to reset.
    - `401/403`: Access token expired or revoked. Prompt the user to reconnect their Strava account.

---

## 2. Server Logs Diagnostics

Server logs are printed as structured JSON lines. Use standard command-line tools to search them:

### Search for Performance Violations:
```bash
tail -n 100 backend.log | grep "PERFORMANCE VIOLATION"
```

### Search for Specific Trace Identifiers:
```bash
grep "requestId" backend.log
```

---

## 3. Client Offline & Degraded Troubleshooting

If the Flutter app displays the "Degraded Runtime Reached" screen:
1. Tap **Retry Connection** to force the app to retry the backend health checks.
2. Verify that your mobile device has active Wi-Fi or cellular connectivity.
3. Check the diagnostic traceback printed inside the error panel to isolate layout rendering bugs.

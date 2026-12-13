# RUNCYRA Operations Runbook

This runbook provides step-by-step procedures for deploying, maintaining, and recovering the Runcyra backend service in staging and production environments.

---

## 1. Environment Configurations

All server settings are loaded from environment variables. Verify that `.env` contains the correct values before starting the application:

```ini
PORT=3000
DATABASE_URL=postgresql://username:password@hostname:5432/dbname
NODE_ENV=production
DB_SSL=true
```

---

## 2. Database Migrations

Database schema updates are fully idempotent and safe to execute during running operations.

### 2.1 Run Migrations
To execute all pending migrations (e.g., creating the `sync_jobs` and `feature_usage` tables):
```bash
npm run migrate --prefix backend
```

### 2.2 Rebuilding Schema
If a database recovery requires rebuilding the schema from scratch:
1. Ensure a complete snapshot backup exists.
2. Run the migration script directly.

---

## 3. Resolving Sync Queue Stalls

If webhook events or manual synchronizations freeze:
1. **Check Sync Job History**:
   Query the sync history endpoint to identify the stalling `jobId` and its status:
   ```bash
   curl -H "Authorization: Bearer <TOKEN>" http://localhost:3000/api/v1/activities/sync/history
   ```
2. **Review Strava API Limits**:
   If job error logs indicate `Strava API rate limit exceeded (429)`, the sync service will automatically back off. Do not trigger manual synchronizations until the next rate limit window opens.
3. **Restart Sync Worker Queue**:
   Restarting the backend application instance resets the in-memory processing queue safely without losing state, as outstanding jobs remain stored in the `sync_jobs` database table.

---

## 4. Recovering from Database Outages

If the application is running in degraded mode due to a PostgreSQL connection drop:
1. Verify network connectivity from the cluster to the RDS endpoint.
2. Verify credentials and SSL parameters in `.env`.
3. Force a manual connectivity check without restarting the server:
   ```bash
   curl http://localhost:3000/health/ready
   ```
   If the response returns `200 OK` with `"status": "ok"`, the application has successfully re-established the database connection.

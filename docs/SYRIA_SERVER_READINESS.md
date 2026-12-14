# Sehati Syria Server Readiness Plan

## Goal
Prepare a Syria-hosted VM for a controlled staging deployment without interrupting the live Android app or moving patient data prematurely.

## Verified current architecture
- Android app: Kotlin / Jetpack Compose, application ID `com.sehati.app`.
- Authentication and primary data: Firebase Authentication + Cloud Firestore.
- Push and authenticated appointment/queue endpoint: Cloudflare Worker (`cloudflare-push/worker.js`).
- Firebase Functions exist in the repository; the email OTP prototype is documented as unused by the Android app. Do not deploy it without confirming current app call sites.
- Firestore rules and indexes are maintained in the repository.
- Flutter work is isolated in `flutter_app/`; it is not yet a production replacement.

## VM target for the 10-day trial (proposed, not yet provisioned)
- Provider: Sham Cloud / Mijad, subject to written confirmation of data-center location and trial terms.
- OS: Ubuntu Server 24.04 LTS.
- CPU/RAM: 8 vCPU / 16 GB RAM.
- Disk: 100 GB SSD/NVMe (confirm type and usable capacity).
- Network: public IPv4; advertised 50 Mbps (confirm guaranteed bandwidth, monthly transfer, and fair-use limits).
- Access: SSH key authentication; no password-based root login.
- Security: provider firewall plus host firewall; expose only required ports; TLS at the public edge.
- Backups: daily automated backups, retention and restore test confirmed in writing; separate storage location. Confirm whether backups remain inside Syria.

## Important architecture decision
The first VM deployment must be a staging/operations host, not an immediate replacement for Firebase:
1. Keep Firebase Auth and Firestore as the live identity/data services during initial VM setup.
2. Keep the existing Cloudflare Worker live until an equivalent endpoint is implemented and tested.
3. Do not copy production patient records to the VM during initial setup.
4. Inventory all Firestore collections, indexes, security rules, Functions, Worker routes, and app call sites before choosing PostgreSQL or migrating any data.
5. If data residency in Syria is mandatory, Firebase/Cloudflare usage must be reviewed separately: deploying a VM in Syria does not move existing Firebase or Cloudflare data into Syria.

## Deployment sequence
### Gate 0 — Provider and cost approval
- Confirm VM SKU, trial start/end, renewal price, taxes, bandwidth, IPv4 fee, storage type, backup price, cancellation process, and exact data-center country/city.
- Do not click Create/Deploy until the full recurring price and trial conversion are understood.

### Gate 1 — Provisioning
- Create Ubuntu 24.04 VM only after Gate 0 approval.
- Save public IP, SSH username, SSH port, region/data-center label, and provider console recovery method.
- Add an SSH public key; never send private keys, passwords, API tokens, Firebase service-account JSON, or signing credentials in chat.

### Gate 2 — Secure baseline
- Update packages; create a non-root sudo user; configure SSH keys; disable root/password SSH after verifying key access.
- Configure UFW/provider firewall with SSH restricted to the operator's current IP where practical; allow only 80/443 when a public web service is actually installed.
- Enable unattended security updates, time synchronization, log rotation, and basic resource/disk monitoring.
- Do not expose PostgreSQL, Redis, Docker daemon, or admin dashboards publicly.

### Gate 3 — Staging only
- Deploy a minimal health-check service behind TLS.
- Add structured logs, uptime checks, and resource monitoring.
- Test restart/recovery and backup restoration using non-production test data.
- No production credentials or patient records until access controls and data handling are reviewed.

### Gate 4 — Backend migration design
- Produce a verified inventory and collection-to-schema map.
- Define API compatibility and authentication verification.
- Design migration/export, integrity checks, rollback, and dual-run strategy.
- Run load/security tests using synthetic data.
- Cut over only after explicit approval and successful acceptance tests; keep the old backend available for rollback.

## Go-live blockers
- No VM has been confirmed as provisioned in the available project context.
- No confirmed written provider quote or data-center location is recorded here.
- No approved Firebase/Firestore-to-new-database migration map exists.
- No production cutover is authorized by this plan.

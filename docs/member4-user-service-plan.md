# Member 4: User Service + Authentication

## Goal
Own user registration, login, JWT authentication, and secure backend configuration.

## Primary Files
- `services/user-service/app.py`
- `services/user-service/requirements.txt`
- `services/user-service/Dockerfile`

## Beginner Learning Steps
1. Learn Python Flask authentication basics.
2. Learn JWT concepts and how tokens work.
3. Learn secure password storage with bcrypt or hashing.
4. Learn how to use environment variables for secrets.
5. Learn how a database connection works with Postgres.

## Tasks
- Review registration and login endpoints in the user service.
- Test JWT token issuance and validation.
- Add or improve password hashing and secure storage.
- Add a cloud DB adapter for `DB_BACKEND`.
- Add configuration for DB host, port, name, user, password.
- Secure secret handling for `JWT_SECRET` and DB credentials.
- Document registration, login, and token usage.
- Ensure Kubernetes Secrets are used for credentials and JWT secrets when deployed to cluster.
- Avoid hardcoded passwords, secrets, or credentials in repo files.

## Deliverables
- Working user service with secure authentication.
- Cloud DB adapter and configuration instructions.
- Example register/login commands and token usage.
- Notes on keeping secrets safe and avoiding hardcoded values.

## Helpful Notes
- Never store plaintext passwords in the repository.
- Keep `JWT_SECRET` configurable through environment variables.
- Test protected routes using an authorization header.
- Coordinate with Member 1 for frontend authentication integration.

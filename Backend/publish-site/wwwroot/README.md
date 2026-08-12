# Frontend Publish Folder

Place the compiled Angular frontend files in this folder for IIS/site-root deployment.

Expected behavior:
- Backend binaries and config files remain at site root.
- Frontend static files are served from `wwwroot`.
- API routes stay under `/api/...` and are not rewritten by SPA fallback.

Typical flow:
1. Build frontend (`ng build`).
2. Copy generated files from `dist/.../browser` into this `wwwroot` folder.
3. Publish the API project.

# Member 1: Frontend + User Flow

## Goal
Build and polish the user-facing React app, connect it to backend services, and validate the full shopping flow.

## Primary Files
- `services/frontend/package.json`
- `services/frontend/src/`
- `services/frontend/public/index.html`
- `services/frontend/nginx.conf`
- `services/frontend/Dockerfile`

## Beginner Learning Steps
1. Learn basic React concepts: components, state, and props.
2. Review the existing `src/App.js` and `src/index.js`.
3. Learn how Docker builds frontend apps: inspect `Dockerfile`.
4. Learn how Nginx serves React apps and handles redirects.
5. Learn how the frontend calls backend APIs using `fetch` or `axios`.

## Tasks
- Open the frontend in your browser and explore every page.
- Confirm the app displays products, cart, checkout, and order history.
- Connect the product listing UI to the `product-service` API.
- Connect login and registration forms to the `user-service` API.
- Connect the checkout flow to the `order-service` API.
- Identify and fix CORS or API routing issues.
- Update `nginx.conf` if routing or proxy settings need change.
- Build and run the frontend Docker image locally.
- Test the UI end-to-end with the backend services.

## Deliverables
- Working frontend UI for product browsing, cart, checkout, and login.
- Docker image that successfully serves the frontend.
- README instructions for how to start the frontend and verify it.
- A demo script with commands that show the frontend working end to end.

## Helpful Notes
- Use `npm install` inside `services/frontend` before running the app.
- Use `docker compose up --build` to run all services together.
- If backend endpoints change, update the frontend API URLs.
- Keep the frontend simple and focus on the core shopping flow.

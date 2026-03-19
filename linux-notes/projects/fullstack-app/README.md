# Fullstack App — Task Manager

A React frontend + Express backend + PostgreSQL task manager. Students download this and deploy it — the goal is deployment practice, not building the app from scratch.

## Architecture

```
frontend/   →  React (Vite) — runs on port 5173 in dev
backend/    →  Express API  — runs on port 4000
PostgreSQL  →  Database     — tasks + users tables
```

## Setup

### 1. Database

Create a PostgreSQL database and run the migration:

```bash
cd backend
cp .env.example .env        # edit with your DB credentials
npm install
node migrate.js             # creates users and tasks tables
```

### 2. Backend

```bash
cd backend
npm start                   # or: pm2 start ecosystem.config.js
```

### 3. Frontend

```bash
cd frontend
cp .env.example .env        # edit API URL if needed
npm install
npm run build               # creates dist/ for production
```

Serve `frontend/dist/` with Nginx and proxy `/api` to the backend.

## API Endpoints

| Method   | Endpoint              | Auth     | Description           |
|----------|-----------------------|----------|-----------------------|
| `POST`   | `/api/auth/register`  | No       | Create account        |
| `POST`   | `/api/auth/login`     | No       | Login, get JWT        |
| `GET`    | `/api/tasks`          | Yes      | List user's tasks     |
| `POST`   | `/api/tasks`          | Yes      | Create a task         |
| `PUT`    | `/api/tasks/:id`      | Yes      | Update a task         |
| `DELETE` | `/api/tasks/:id`      | Yes      | Delete a task         |
| `GET`    | `/health`             | No       | Health check          |

# Express API — ChaiCode Courses

A simple Node.js Express REST API with in-memory data. No database required — this project exists purely for **deployment practice**.

## Quick Start

```bash
npm install
cp .env.example .env
npm start
```

For development with auto-reload:

```bash
npm run dev
```

## Files

| File                   | Purpose                          |
|------------------------|----------------------------------|
| `server.js`            | Express app and route handlers   |
| `data.js`              | In-memory courses data           |
| `package.json`         | Dependencies and scripts         |
| `.env.example`         | Environment variable template    |
| `ecosystem.config.js`  | PM2 process manager config       |

## API Endpoints

| Method   | Endpoint              | Description             |
|----------|-----------------------|-------------------------|
| `GET`    | `/health`             | Health check            |
| `GET`    | `/api/courses`        | List all courses        |
| `GET`    | `/api/courses/:id`    | Get a single course     |
| `POST`   | `/api/courses`        | Add a new course        |
| `PUT`    | `/api/courses/:id`    | Update a course         |
| `DELETE` | `/api/courses/:id`    | Delete a course         |

## Deployment with PM2

```bash
npm install -g pm2
pm2 start ecosystem.config.js
pm2 save
pm2 startup
```

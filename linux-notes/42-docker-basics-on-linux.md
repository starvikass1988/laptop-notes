# Lesson 42: Docker Basics on Linux

## Topic
Installing Docker on Ubuntu, understanding images and containers, running and managing containers, writing basic Dockerfiles, and introducing Docker Compose. This lesson provides the Linux-specific foundation — see `docker-notes/` for a deep dive into Docker concepts.

---

## WHY THIS MATTERS

Docker changed how software is deployed. Before Docker, "it works on my machine" was the most dreaded phrase in software. Developers would build applications on macOS, test on Ubuntu, and deploy to CentOS — and things would break at every stage because each environment was subtly different.

Docker solves this by packaging your application AND its entire environment into a single portable unit called a container. As a DevOps engineer, Docker is not optional — it is how modern applications are built, shipped, and run. Understanding Docker on Linux specifically matters because production containers almost always run on Linux, even if developers use macOS or Windows locally.

> **Note:** This lesson covers Docker essentials from a Linux sysadmin perspective. For comprehensive Docker training including multi-stage builds, networking, volumes, and orchestration, refer to the dedicated `docker-notes/` course materials.

---

## Story: The Shipping Container (Brief)

Before the 1950s, shipping goods internationally was chaos. Every port had different equipment. Loading a ship took weeks. Cargo was damaged, stolen, or lost because every crate was a different size.

Then Malcolm McLean invented the standardized shipping container. It did not matter what was inside — electronics, grain, clothing — the container was always the same size, stackable, and fit on any ship, truck, or train.

Docker containers are the same idea for software. It does not matter if your app uses Node.js 18 or Python 3.11, PostgreSQL or MongoDB — the container is standardized. Any machine running Docker can run your container. Ship it anywhere, and it works identically.

That is the promise, and on Linux, Docker runs natively without any virtualization layer — making it the fastest and most natural home for containers.

---

## Docker Architecture on Linux

```mermaid
graph TD
    A[Your Application Code] -->|Dockerfile| B[docker build]
    B --> C[Docker Image]
    C -->|docker run| D[Running Container]
    D --> E[Accessible on port]

    C -->|docker push| F[Docker Hub / Registry]
    F -->|docker pull| C

    subgraph "Linux Host"
        G[Docker Daemon] --> D
        G --> H[Container 1: Node.js App]
        G --> I[Container 2: PostgreSQL]
        G --> J[Container 3: Nginx]
    end

    style A fill:#e8f5e9
    style B fill:#fff3e0
    style C fill:#e3f2fd
    style D fill:#fce4ec
    style F fill:#f3e5f5
```

## Docker Workflow

```mermaid
graph LR
    A[Dockerfile] -->|build| B[Image]
    B -->|run| C[Container]
    C -->|stop| D[Stopped Container]
    D -->|start| C
    D -->|rm| E[Removed]
    B -->|push| F[Registry]
    F -->|pull| B

    style A fill:#fff3e0
    style B fill:#e3f2fd
    style C fill:#e8f5e9
    style D fill:#ffebee
    style F fill:#f3e5f5
```

---

## Command Reference

### Installing Docker on Ubuntu

#### SYNTAX
```bash
# Remove old versions
sudo apt remove docker docker-engine docker.io containerd runc 2>/dev/null

# Install prerequisites
sudo apt update
sudo apt install -y ca-certificates curl gnupg

# Add Docker's official GPG key
sudo install -m 0755 -d /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/ubuntu/gpg | \
  sudo gpg --dearmor -o /etc/apt/keyrings/docker.gpg
sudo chmod a+r /etc/apt/keyrings/docker.gpg

# Add the Docker repository
echo \
  "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] \
  https://download.docker.com/linux/ubuntu \
  $(. /etc/os-release && echo "$VERSION_CODENAME") stable" | \
  sudo tee /etc/apt/sources.list.d/docker.list > /dev/null

# Install Docker Engine
sudo apt update
sudo apt install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
```

#### Verify Installation
```bash
sudo docker run hello-world
```

#### OUTPUT
```
Hello from Docker!
This message shows that your installation appears to be working correctly.
...
```

---

### Post-Install: Run Docker Without sudo

```bash
# Create docker group (may already exist)
sudo groupadd docker

# Add your user to docker group
sudo usermod -aG docker $USER

# Apply new group membership
newgrp docker

# Verify — no sudo needed
docker run hello-world
```

---

### Enable Docker to Start on Boot

```bash
sudo systemctl enable docker
sudo systemctl enable containerd
```

---

### docker run — Running Containers

#### SYNTAX
```bash
docker run [OPTIONS] IMAGE [COMMAND] [ARGS...]
```

#### FLAGS
| Flag | Description |
|------|-------------|
| `-d` | Run in detached mode (background) |
| `-p HOST:CONTAINER` | Map host port to container port |
| `--name NAME` | Assign a name to the container |
| `-e KEY=VALUE` | Set environment variable |
| `-v HOST:CONTAINER` | Mount a volume |
| `--rm` | Remove container when it stops |
| `-it` | Interactive mode with terminal (for shells) |
| `--restart always` | Auto-restart on failure or reboot |
| `--network NAME` | Connect to a Docker network |

#### Examples
```bash
# Run Nginx on port 8080
docker run -d -p 8080:80 --name my-nginx nginx

# Run Node.js app with environment variable
docker run -d -p 3000:3000 -e NODE_ENV=production --name myapp my-node-app

# Run interactive Ubuntu shell
docker run -it ubuntu bash

# Run with auto-restart and volume mount
docker run -d \
  --name postgres-db \
  --restart always \
  -p 5432:5432 \
  -e POSTGRES_PASSWORD=secret \
  -v pgdata:/var/lib/postgresql/data \
  postgres:16
```

---

### docker ps — Listing Containers

#### SYNTAX
```bash
docker ps [OPTIONS]
```

#### FLAGS
| Flag | Description |
|------|-------------|
| (none) | Show running containers |
| `-a` | Show all containers (including stopped) |
| `-q` | Show only container IDs |
| `--format` | Custom output format |
| `-f "status=exited"` | Filter by status |

#### OUTPUT
```
CONTAINER ID   IMAGE     COMMAND                  CREATED       STATUS       PORTS                  NAMES
a1b2c3d4e5f6   nginx     "/docker-entrypoint..."  2 hours ago   Up 2 hours   0.0.0.0:8080->80/tcp   my-nginx
f6e5d4c3b2a1   postgres  "docker-entrypoint..."   3 hours ago   Up 3 hours   0.0.0.0:5432->5432/tcp postgres-db
```

---

### docker images — Listing Images

#### SYNTAX
```bash
docker images [OPTIONS]
```

#### FLAGS
| Flag | Description |
|------|-------------|
| (none) | List all local images |
| `-q` | Show only image IDs |
| `--format` | Custom output format |
| `-f "dangling=true"` | Show untagged images |

#### OUTPUT
```
REPOSITORY   TAG       IMAGE ID       CREATED        SIZE
nginx        latest    a1b2c3d4e5f6   2 weeks ago    142MB
postgres     16        f6e5d4c3b2a1   3 weeks ago    379MB
node         20        b2c3d4e5f6a1   1 week ago     1.09GB
```

---

### Managing Containers

```bash
# Stop a container
docker stop my-nginx

# Start a stopped container
docker start my-nginx

# Restart a container
docker restart my-nginx

# View logs
docker logs my-nginx
docker logs -f my-nginx       # Follow (like tail -f)
docker logs --tail 50 my-nginx # Last 50 lines

# Execute command inside running container
docker exec -it my-nginx bash
docker exec my-nginx cat /etc/nginx/nginx.conf

# Remove a stopped container
docker rm my-nginx

# Force remove a running container
docker rm -f my-nginx

# Remove all stopped containers
docker container prune
```

---

### Dockerfile Basics

A Dockerfile is a recipe for building a Docker image.

#### SYNTAX — Basic Dockerfile for Node.js
```dockerfile
# Start from official Node.js image
FROM node:20-alpine

# Set working directory inside container
WORKDIR /app

# Copy package files first (for layer caching)
COPY package*.json ./

# Install dependencies
RUN npm ci --production

# Copy application code
COPY . .

# Expose the port your app uses
EXPOSE 3000

# Define the command to run
CMD ["node", "server.js"]
```

#### Key Dockerfile Instructions

| Instruction | Description |
|-------------|-------------|
| `FROM` | Base image to build from |
| `WORKDIR` | Set working directory |
| `COPY` | Copy files from host to image |
| `RUN` | Execute command during build |
| `EXPOSE` | Document which port the app uses |
| `CMD` | Default command when container starts |
| `ENV` | Set environment variable |
| `ARG` | Build-time variable |
| `ENTRYPOINT` | Fixed command (CMD becomes arguments) |
| `VOLUME` | Create mount point |

#### Building an Image
```bash
# Build from Dockerfile in current directory
docker build -t my-node-app .

# Build with specific tag
docker build -t my-node-app:v1.0.0 .

# Build with no cache (force fresh build)
docker build --no-cache -t my-node-app .
```

#### OUTPUT
```
[+] Building 12.3s (10/10) FINISHED
 => [1/5] FROM node:20-alpine
 => [2/5] WORKDIR /app
 => [3/5] COPY package*.json ./
 => [4/5] RUN npm ci --production
 => [5/5] COPY . .
 => exporting to image
 => => naming to docker.io/library/my-node-app:latest
```

---

### .dockerignore

Just like `.gitignore`, this prevents unnecessary files from being copied into the image.

```
node_modules
npm-debug.log
.git
.gitignore
.env
Dockerfile
docker-compose.yml
README.md
.DS_Store
```

---

### Docker Compose Basics

Docker Compose lets you define and run multi-container applications with a single YAML file.

#### SYNTAX — docker-compose.yml
```yaml
version: '3.8'

services:
  app:
    build: .
    ports:
      - "3000:3000"
    environment:
      - NODE_ENV=production
      - DATABASE_URL=postgres://user:pass@db:5432/myapp
    depends_on:
      - db
    restart: always

  db:
    image: postgres:16
    environment:
      - POSTGRES_USER=user
      - POSTGRES_PASSWORD=pass
      - POSTGRES_DB=myapp
    volumes:
      - pgdata:/var/lib/postgresql/data
    restart: always

  nginx:
    image: nginx:alpine
    ports:
      - "80:80"
    volumes:
      - ./nginx.conf:/etc/nginx/nginx.conf:ro
    depends_on:
      - app
    restart: always

volumes:
  pgdata:
```

#### Compose Commands
```bash
# Start all services (detached)
docker compose up -d

# View running services
docker compose ps

# View logs
docker compose logs
docker compose logs -f app    # Follow specific service

# Stop all services
docker compose down

# Stop and remove volumes (CAREFUL — deletes data)
docker compose down -v

# Rebuild images
docker compose build
docker compose up -d --build
```

---

### Useful Docker System Commands

```bash
# Show disk usage
docker system df

# OUTPUT
# TYPE            TOTAL   ACTIVE   SIZE      RECLAIMABLE
# Images          5       3        2.1GB     800MB (38%)
# Containers      3       3        50MB      0B (0%)
# Volumes         2       2        500MB     0B (0%)

# Remove all unused resources
docker system prune

# Remove everything including volumes (DANGEROUS)
docker system prune -a --volumes

# Inspect a container's details
docker inspect my-nginx

# View container resource usage
docker stats
```

---

### Docker Networking Basics

```bash
# List networks
docker network ls

# Create a custom network
docker network create myapp-network

# Run container on custom network
docker run -d --network myapp-network --name api my-node-app
docker run -d --network myapp-network --name db postgres:16

# Containers on the same network can reach each other by name
# From 'api' container: postgres://db:5432/myapp
```

---

### Docker Volumes

```bash
# Create a named volume
docker volume create pgdata

# List volumes
docker volume ls

# Inspect a volume
docker volume inspect pgdata

# Remove unused volumes
docker volume prune
```

---

## Quick Reference: Image vs Container

| Concept | Analogy | Description |
|---------|---------|-------------|
| **Image** | Blueprint / Recipe | Read-only template with OS, runtime, app code |
| **Container** | Running building / Cooked meal | A running instance of an image |
| **Dockerfile** | Instructions to architect | Steps to build the image |
| **Registry** | Blueprint warehouse | Where images are stored (Docker Hub) |
| **Volume** | External hard drive | Persistent storage that survives container deletion |

---

## Key Takeaways

1. **Install Docker from the official repository** — not the Ubuntu default `docker.io` package, which is outdated.

2. **Add your user to the docker group** — avoids `sudo` for every command, but understand this grants root-equivalent access.

3. **Images are blueprints, containers are running instances** — one image can spawn many containers.

4. **Dockerfiles should be optimized** — copy `package.json` before source code to leverage layer caching.

5. **Docker Compose simplifies multi-container setups** — define your entire stack in one YAML file.

6. **Use `.dockerignore`** — keep images small by excluding `node_modules`, `.git`, and `.env` files.

7. **Docker runs natively on Linux** — no VM overhead like macOS/Windows, making Linux the ideal Docker host.

8. **For deep Docker knowledge, see `docker-notes/`** — this lesson is the Linux foundation; the dedicated course covers advanced topics.

# Recording Guide: Lesson 42 — Docker Basics on Linux

## Total Estimated Time: 45–55 minutes

---

## Segment 1: Introduction and Story (4 minutes)

### What to Show
- Terminal on a fresh Ubuntu VPS
- Title: "Docker Basics on Linux"

### What to Explain
- The shipping container analogy — brief version
- Why Docker on Linux is special (native, no VM layer)
- Clarify: this is the Linux/DevOps perspective; docker-notes has the deep dive
- Show the Dockerfile-to-container Mermaid diagram

### Key Talking Points
- "Docker on Linux runs natively — no Docker Desktop, no VM, just the engine"
- "By end of this lesson, you will build an image and run a multi-container app"

---

## Segment 2: Installing Docker on Ubuntu (8 minutes)

### What to Show
- Full installation process from the official Docker docs
- Remove any old Docker packages
- Add the GPG key and repository
- Install docker-ce and plugins
- Run `docker run hello-world` to verify
- Add user to docker group

### What to Explain
- Why we use Docker's official repo instead of Ubuntu's `docker.io` package
- What each installation step does (GPG key = verify packages are authentic)
- Why the docker group matters (no more sudo)
- Enable Docker on boot with systemctl

### Demo Commands
```bash
sudo apt update
sudo apt install -y ca-certificates curl gnupg
# ... full install sequence
sudo docker run hello-world
sudo usermod -aG docker $USER
newgrp docker
docker run hello-world  # no sudo
```

---

## Segment 3: Running Containers (10 minutes)

### What to Show
- `docker run` with Nginx — map port 8080 to 80
- Open browser to show Nginx welcome page
- `docker ps` to see running container
- `docker logs` to see access logs
- `docker exec -it` to get a shell inside the container
- `docker stop` and `docker rm`
- Run a PostgreSQL container with environment variables and volume

### What to Explain
- `-d` for detached (background) mode
- `-p HOST:CONTAINER` port mapping — "host port 8080 maps to container port 80"
- `--name` for human-readable names
- `-e` for environment variables (how you configure containers)
- `-v` for persistent data (volumes survive container removal)
- `--restart always` for production containers

### Demo Commands
```bash
docker run -d -p 8080:80 --name web nginx
docker ps
curl localhost:8080
docker logs web
docker exec -it web bash
docker stop web && docker rm web
```

---

## Segment 4: Images and Docker Hub (5 minutes)

### What to Show
- `docker images` to list local images
- `docker pull node:20-alpine` to download an image
- Browse Docker Hub briefly in browser
- Show image size differences (node vs node:alpine)
- `docker image prune` and `docker system df`

### What to Explain
- Images are layered — each instruction in Dockerfile creates a layer
- Alpine images are smaller (5MB base vs 70MB+ for Ubuntu)
- Tags: `latest` vs specific versions (always pin versions in production)
- Docker Hub is the default registry — you can also use private registries

---

## Segment 5: Writing a Dockerfile (10 minutes)

### What to Show
- Create a simple Express app (3-4 files)
- Write a Dockerfile step by step
- Create `.dockerignore`
- Build the image with `docker build -t my-api .`
- Run the container and test with curl
- Show layer caching — change source code, rebuild, see which layers are cached

### What to Explain
- FROM: every image starts from a base
- WORKDIR: sets the directory inside the container
- COPY package*.json first, then RUN npm ci — this is the caching trick
- COPY . . — then copy the rest of the source code
- EXPOSE: documentation only, does not actually publish the port
- CMD: the command that runs when the container starts

### Demo Commands
```bash
mkdir demo-app && cd demo-app
# Create package.json and server.js
# Create Dockerfile
# Create .dockerignore
docker build -t my-api .
docker run -d -p 3000:3000 --name api my-api
curl localhost:3000
```

---

## Segment 6: Docker Compose (10 minutes)

### What to Show
- Create a `docker-compose.yml` with app + database + nginx
- `docker compose up -d`
- `docker compose ps` to see all services
- `docker compose logs -f`
- Test the app through nginx
- `docker compose down`
- Show `docker compose down -v` and explain the danger

### What to Explain
- Compose defines your entire stack in one file
- `depends_on` controls startup order (but NOT readiness)
- Services on the same compose network can reach each other by service name
- Named volumes persist data between restarts
- Compose is for development and simple production — Kubernetes is for large-scale

### Demo Commands
```bash
# Create docker-compose.yml
docker compose up -d
docker compose ps
docker compose logs -f app
curl localhost
docker compose down
```

---

## Segment 7: Cleanup and System Commands (3 minutes)

### What to Show
- `docker system df` to show disk usage
- `docker system prune` to clean up
- `docker stats` to show live resource usage

### What to Explain
- Docker can consume significant disk space over time
- Regular pruning keeps the system clean
- `docker stats` is your quick resource monitor for containers

---

## Segment 8: Recap and Preview (3 minutes)

### What to Show
- Summary of commands covered
- Point to `docker-notes/` for the deep dive course

### What to Explain
- Docker installed, images pulled, containers run, Dockerfile written, Compose used
- "This is the foundation — now you can containerize any application"
- Next lesson: hands-on lab deploying an Express API without Docker (traditional PM2 + Nginx)
- Docker deployment patterns will be covered in docker-notes

---

## Production Notes

- **Screen layout**: Terminal full screen, browser tab ready for Docker Hub and testing
- **Font size**: 18px minimum
- **Pause points**: After successful `hello-world`, after Dockerfile build, after Compose up
- **Common student issues**: Forgetting to add user to docker group, port conflicts, not creating .dockerignore
- **Pre-recording prep**: Pull images in advance (`nginx`, `node:20-alpine`, `postgres:16`) to avoid long download waits during recording

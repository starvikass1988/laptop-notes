const API_URL = import.meta.env.VITE_API_URL || "http://localhost:4000";

function getToken() {
    return localStorage.getItem("token");
}

async function request(path, options = {}) {
    const headers = { "Content-Type": "application/json" };
    const token = getToken();
    if (token) {
        headers["Authorization"] = `Bearer ${token}`;
    }

    const res = await fetch(`${API_URL}${path}`, {
        ...options,
        headers: { ...headers, ...options.headers },
    });

    const data = await res.json();
    if (!res.ok) {
        throw new Error(data.error || "Request failed");
    }
    return data;
}

// Auth
export async function register(username, password) {
    const data = await request("/api/auth/register", {
        method: "POST",
        body: JSON.stringify({ username, password }),
    });
    localStorage.setItem("token", data.token);
    return data.user;
}

export async function login(username, password) {
    const data = await request("/api/auth/login", {
        method: "POST",
        body: JSON.stringify({ username, password }),
    });
    localStorage.setItem("token", data.token);
    return data.user;
}

export function logout() {
    localStorage.removeItem("token");
}

export function isLoggedIn() {
    return !!getToken();
}

// Tasks
export async function getTasks() {
    return request("/api/tasks");
}

export async function createTask(title) {
    return request("/api/tasks", {
        method: "POST",
        body: JSON.stringify({ title }),
    });
}

export async function updateTask(id, data) {
    return request(`/api/tasks/${id}`, {
        method: "PUT",
        body: JSON.stringify(data),
    });
}

export async function deleteTask(id) {
    return request(`/api/tasks/${id}`, { method: "DELETE" });
}

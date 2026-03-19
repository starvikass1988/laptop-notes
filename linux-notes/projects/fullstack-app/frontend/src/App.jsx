import { useState, useEffect } from "react";
import * as api from "./api";

function App() {
    const [user, setUser] = useState(null);
    const [tasks, setTasks] = useState([]);
    const [newTask, setNewTask] = useState("");
    const [authForm, setAuthForm] = useState({ username: "", password: "" });
    const [isRegistering, setIsRegistering] = useState(false);
    const [error, setError] = useState("");

    // Check if already logged in
    useEffect(() => {
        if (api.isLoggedIn()) {
            loadTasks();
            setUser({ loggedIn: true });
        }
    }, []);

    async function loadTasks() {
        try {
            const data = await api.getTasks();
            setTasks(data);
        } catch (err) {
            setError(err.message);
        }
    }

    async function handleAuth(e) {
        e.preventDefault();
        setError("");
        try {
            const { username, password } = authForm;
            if (isRegistering) {
                await api.register(username, password);
            } else {
                await api.login(username, password);
            }
            setUser({ loggedIn: true });
            setAuthForm({ username: "", password: "" });
            loadTasks();
        } catch (err) {
            setError(err.message);
        }
    }

    function handleLogout() {
        api.logout();
        setUser(null);
        setTasks([]);
    }

    async function handleAddTask(e) {
        e.preventDefault();
        if (!newTask.trim()) return;
        try {
            await api.createTask(newTask.trim());
            setNewTask("");
            loadTasks();
        } catch (err) {
            setError(err.message);
        }
    }

    async function handleToggle(task) {
        try {
            await api.updateTask(task.id, { completed: !task.completed });
            loadTasks();
        } catch (err) {
            setError(err.message);
        }
    }

    async function handleDelete(id) {
        try {
            await api.deleteTask(id);
            loadTasks();
        } catch (err) {
            setError(err.message);
        }
    }

    // ── Auth Screen ──
    if (!user) {
        return (
            <div style={styles.container}>
                <h1 style={styles.title}>Task Manager</h1>
                <form onSubmit={handleAuth} style={styles.form}>
                    <h2>{isRegistering ? "Register" : "Login"}</h2>
                    {error && <p style={styles.error}>{error}</p>}
                    <input
                        type="text"
                        placeholder="Username"
                        value={authForm.username}
                        onChange={(e) => setAuthForm({ ...authForm, username: e.target.value })}
                        style={styles.input}
                    />
                    <input
                        type="password"
                        placeholder="Password"
                        value={authForm.password}
                        onChange={(e) => setAuthForm({ ...authForm, password: e.target.value })}
                        style={styles.input}
                    />
                    <button type="submit" style={styles.btn}>
                        {isRegistering ? "Register" : "Login"}
                    </button>
                    <p style={styles.switch}>
                        {isRegistering ? "Already have an account?" : "Need an account?"}{" "}
                        <span
                            onClick={() => { setIsRegistering(!isRegistering); setError(""); }}
                            style={styles.link}
                        >
                            {isRegistering ? "Login" : "Register"}
                        </span>
                    </p>
                </form>
            </div>
        );
    }

    // ── Task Screen ──
    return (
        <div style={styles.container}>
            <div style={styles.header}>
                <h1 style={styles.title}>Task Manager</h1>
                <button onClick={handleLogout} style={styles.logoutBtn}>Logout</button>
            </div>

            {error && <p style={styles.error}>{error}</p>}

            <form onSubmit={handleAddTask} style={styles.addForm}>
                <input
                    type="text"
                    placeholder="New task..."
                    value={newTask}
                    onChange={(e) => setNewTask(e.target.value)}
                    style={styles.input}
                />
                <button type="submit" style={styles.btn}>Add</button>
            </form>

            <ul style={styles.taskList}>
                {tasks.length === 0 && <p style={styles.empty}>No tasks yet. Add one above.</p>}
                {tasks.map((task) => (
                    <li key={task.id} style={styles.taskItem}>
                        <label style={styles.taskLabel}>
                            <input
                                type="checkbox"
                                checked={task.completed}
                                onChange={() => handleToggle(task)}
                            />
                            <span style={{
                                ...styles.taskText,
                                textDecoration: task.completed ? "line-through" : "none",
                                opacity: task.completed ? 0.5 : 1,
                            }}>
                                {task.title}
                            </span>
                        </label>
                        <button onClick={() => handleDelete(task.id)} style={styles.deleteBtn}>
                            Delete
                        </button>
                    </li>
                ))}
            </ul>
        </div>
    );
}

const styles = {
    container: {
        maxWidth: 520,
        margin: "40px auto",
        padding: "0 20px",
        fontFamily: "-apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif",
    },
    title: { fontSize: "1.8rem", marginBottom: 20 },
    header: { display: "flex", justifyContent: "space-between", alignItems: "center" },
    form: {
        background: "#f9f9f9",
        padding: 24,
        borderRadius: 8,
        display: "flex",
        flexDirection: "column",
        gap: 12,
    },
    input: {
        padding: "10px 12px",
        fontSize: "1rem",
        border: "1px solid #ccc",
        borderRadius: 6,
        outline: "none",
    },
    btn: {
        padding: "10px 20px",
        fontSize: "1rem",
        background: "#e85d04",
        color: "#fff",
        border: "none",
        borderRadius: 6,
        cursor: "pointer",
    },
    logoutBtn: {
        padding: "6px 14px",
        fontSize: "0.9rem",
        background: "#555",
        color: "#fff",
        border: "none",
        borderRadius: 6,
        cursor: "pointer",
    },
    error: { color: "red", fontSize: "0.9rem" },
    switch: { fontSize: "0.9rem", textAlign: "center" },
    link: { color: "#e85d04", cursor: "pointer", fontWeight: 600 },
    addForm: { display: "flex", gap: 8, marginBottom: 20 },
    taskList: { listStyle: "none", padding: 0 },
    taskItem: {
        display: "flex",
        justifyContent: "space-between",
        alignItems: "center",
        padding: "10px 0",
        borderBottom: "1px solid #eee",
    },
    taskLabel: { display: "flex", alignItems: "center", gap: 10, cursor: "pointer" },
    taskText: { fontSize: "1rem" },
    deleteBtn: {
        padding: "4px 10px",
        fontSize: "0.8rem",
        background: "#dc3545",
        color: "#fff",
        border: "none",
        borderRadius: 4,
        cursor: "pointer",
    },
    empty: { color: "#999", fontStyle: "italic" },
};

export default App;

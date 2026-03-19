const express = require("express");
const pool = require("../database");
const auth = require("../middleware/auth");

const router = express.Router();

// All task routes require authentication
router.use(auth);

// GET /api/tasks — list current user's tasks
router.get("/", async (req, res) => {
    try {
        const result = await pool.query(
            "SELECT * FROM tasks WHERE user_id = $1 ORDER BY created_at DESC",
            [req.user.id]
        );
        res.json(result.rows);
    } catch (err) {
        console.error("Get tasks error:", err.message);
        res.status(500).json({ error: "Server error" });
    }
});

// POST /api/tasks — create a task
router.post("/", async (req, res) => {
    try {
        const { title } = req.body;
        if (!title) {
            return res.status(400).json({ error: "Title is required" });
        }

        const result = await pool.query(
            "INSERT INTO tasks (user_id, title) VALUES ($1, $2) RETURNING *",
            [req.user.id, title]
        );
        res.status(201).json(result.rows[0]);
    } catch (err) {
        console.error("Create task error:", err.message);
        res.status(500).json({ error: "Server error" });
    }
});

// PUT /api/tasks/:id — update a task
router.put("/:id", async (req, res) => {
    try {
        const { title, completed } = req.body;
        const result = await pool.query(
            `UPDATE tasks SET
                title = COALESCE($1, title),
                completed = COALESCE($2, completed)
            WHERE id = $3 AND user_id = $4
            RETURNING *`,
            [title, completed, req.params.id, req.user.id]
        );

        if (result.rows.length === 0) {
            return res.status(404).json({ error: "Task not found" });
        }
        res.json(result.rows[0]);
    } catch (err) {
        console.error("Update task error:", err.message);
        res.status(500).json({ error: "Server error" });
    }
});

// DELETE /api/tasks/:id — delete a task
router.delete("/:id", async (req, res) => {
    try {
        const result = await pool.query(
            "DELETE FROM tasks WHERE id = $1 AND user_id = $2 RETURNING *",
            [req.params.id, req.user.id]
        );

        if (result.rows.length === 0) {
            return res.status(404).json({ error: "Task not found" });
        }
        res.json({ message: "Task deleted" });
    } catch (err) {
        console.error("Delete task error:", err.message);
        res.status(500).json({ error: "Server error" });
    }
});

module.exports = router;

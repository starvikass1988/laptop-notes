require("dotenv").config();
const express = require("express");
const cors = require("cors");
const data = require("./data");

const app = express();
const PORT = process.env.PORT || 3000;

// Middleware
app.use(cors());
app.use(express.json());

// ── Health check ──
app.get("/health", (req, res) => {
    res.json({ status: "ok", uptime: process.uptime() });
});

// ── GET all courses ──
app.get("/api/courses", (req, res) => {
    res.json(data.getAll());
});

// ── GET single course ──
app.get("/api/courses/:id", (req, res) => {
    const course = data.getById(Number(req.params.id));
    if (!course) {
        return res.status(404).json({ error: "Course not found" });
    }
    res.json(course);
});

// ── POST create course ──
app.post("/api/courses", (req, res) => {
    const { title, price, instructor } = req.body;
    if (!title || price === undefined || !instructor) {
        return res.status(400).json({ error: "title, price, and instructor are required" });
    }
    const course = data.create({ title, price, instructor });
    res.status(201).json(course);
});

// ── PUT update course ──
app.put("/api/courses/:id", (req, res) => {
    const updated = data.update(Number(req.params.id), req.body);
    if (!updated) {
        return res.status(404).json({ error: "Course not found" });
    }
    res.json(updated);
});

// ── DELETE course ──
app.delete("/api/courses/:id", (req, res) => {
    const deleted = data.remove(Number(req.params.id));
    if (!deleted) {
        return res.status(404).json({ error: "Course not found" });
    }
    res.json({ message: "Course deleted", course: deleted });
});

// ── Start server ──
app.listen(PORT, () => {
    console.log(`Server running on port ${PORT}`);
});

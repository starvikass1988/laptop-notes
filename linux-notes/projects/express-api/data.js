let courses = [
    {
        id: 1,
        title: "JavaScript Foundations",
        price: 0,
        instructor: "Hitesh Choudhary",
    },
    {
        id: 2,
        title: "Node.js Backend Mastery",
        price: 29,
        instructor: "Hitesh Choudhary",
    },
    {
        id: 3,
        title: "React from Scratch",
        price: 29,
        instructor: "Anurag Tiwari",
    },
    {
        id: 4,
        title: "Linux & DevOps",
        price: 49,
        instructor: "Hitesh Choudhary",
    },
    {
        id: 5,
        title: "Python for Beginners",
        price: 0,
        instructor: "Anurag Tiwari",
    },
];

function getAll() {
    return courses;
}

function getById(id) {
    return courses.find((c) => c.id === id);
}

function create(course) {
    const newId = courses.length > 0 ? Math.max(...courses.map((c) => c.id)) + 1 : 1;
    const newCourse = { id: newId, ...course };
    courses.push(newCourse);
    return newCourse;
}

function update(id, data) {
    const index = courses.findIndex((c) => c.id === id);
    if (index === -1) return null;
    courses[index] = { ...courses[index], ...data, id };
    return courses[index];
}

function remove(id) {
    const index = courses.findIndex((c) => c.id === id);
    if (index === -1) return null;
    const deleted = courses.splice(index, 1);
    return deleted[0];
}

module.exports = { getAll, getById, create, update, remove };

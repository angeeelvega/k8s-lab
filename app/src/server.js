const express = require("express");
const { courses } = require("./courses");

// PORT, LOG_LEVEL y ENVIRONMENT llegan del chart de Helm.
// Dev y prod cambian esos valores sin reconstruir la imagen.
const createServer = () => {
  const app = express();

  app.get("/health", (_req, res) => {
    res.json({
      status: "ok",
      environment: process.env.ENVIRONMENT || "local",
      logLevel: process.env.LOG_LEVEL || "info",
    });
  });

  app.get("/courses", (_req, res) => {
    res.json(courses);
  });

  app.get("/courses/:id", (req, res) => {
    const course = courses.find((item) => item.id === req.params.id);
    if (!course) {
      res.status(404).json({ error: "curso no encontrado" });
      return;
    }
    res.json(course);
  });

  return app;
};

const listen = () => {
  const port = Number(process.env.PORT || 3000);
  const server = createServer().listen(port, () => {
    console.log(
      JSON.stringify({
        msg: "escuchando",
        port,
        environment: process.env.ENVIRONMENT || "local",
        logLevel: process.env.LOG_LEVEL || "info",
      }),
    );
  });
  return server;
};

if (require.main === module) {
  listen();
}

module.exports = { createServer, listen };

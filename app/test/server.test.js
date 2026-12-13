const { describe, it, before, after } = require("node:test");
const assert = require("node:assert/strict");
const { createServer } = require("../src/server");

describe("campus-api", () => {
  let server;
  let port;

  before(async () => {
    server = createServer().listen(0, "127.0.0.1");
    await new Promise((resolve) => server.once("listening", resolve));
    port = server.address().port;
  });

  after(() => new Promise((resolve) => server.close(resolve)));

  it("responde salud con el entorno configurado", async () => {
    const response = await fetch(`http://127.0.0.1:${port}/health`);
    const body = await response.json();

    assert.equal(response.status, 200);
    assert.equal(body.status, "ok");
    assert.equal(body.environment, "local");
  });

  it("lista los cursos", async () => {
    const response = await fetch(`http://127.0.0.1:${port}/courses`);
    const body = await response.json();

    assert.equal(response.status, 200);
    assert.ok(body.some((course) => course.id === "arq-301"));
  });

  it("devuelve un curso existente", async () => {
    const response = await fetch(`http://127.0.0.1:${port}/courses/arq-101`);
    const body = await response.json();

    assert.equal(response.status, 200);
    assert.equal(body.name, "Arquitectura de software");
  });

  it("responde 404 si el curso no existe", async () => {
    const response = await fetch(`http://127.0.0.1:${port}/courses/no-existe`);

    assert.equal(response.status, 404);
  });
});

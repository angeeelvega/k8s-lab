# k8s-lab

Microservicio de catálogo de cursos desplegado con Docker, Helm y Argo CD. Un push a `main` construye la imagen, la publica y Argo CD actualiza el clúster.

## Arquitectura

```text
git push (main, cambios en app/)
        │
        ▼
GitHub Actions
        ├─ npm test
        ├─ docker build y push a GHCR
        └─ commit del tag nuevo en charts/campus-api/values.yaml
                    │
                    ▼
              Argo CD, dentro del clúster
                    ├─ campus-dev   ← values.yaml + values-dev.yaml
                    └─ campus-prod  ← values.yaml + values-prod.yaml
```

Hay un solo servicio, `campus-api`. Los entornos no son dos imágenes distintas: son el mismo chart con valores distintos.

| | Desarrollo | Producción |
|---|---|---|
| Namespace | `campus-dev` | `campus-prod` |
| Réplicas | 1 | 2 |
| `ENVIRONMENT` | `dev` | `prod` |
| `LOG_LEVEL` | `debug` | `warn` |

`GET /health` devuelve el entorno y el nivel de log, así se ve qué override quedó aplicado.

## Estructura

```text
app/                         API Node y Dockerfile
charts/campus-api/           chart de Helm
  values.yaml                valores por defecto
  values-dev.yaml            override de desarrollo
  values-prod.yaml           override de producción
gitops/                      Applications de Argo CD
.github/workflows/           pipeline de GitHub Actions
scripts/up.sh                crea el clúster local y sincroniza
scripts/down.sh              borra el clúster
```

## Requisitos

- Docker
- kind
- kubectl
- Helm, solo si vas a renderizar el chart en local
- Un clúster creado con `./scripts/up.sh` (kind)

## Puesta en marcha

```bash
./scripts/up.sh
```

El script crea el clúster `k8s-lab`, construye `ghcr.io/angeeelvega/k8s-lab:latest`, la carga en kind, instala Argo CD v3.6.6 y aplica las dos Applications. Argo CD lee este repositorio y hace el deploy. No hace falta un `helm install` manual.

Cuando termina:

```bash
kubectl -n campus-dev port-forward svc/campus-api 8080:80
curl http://127.0.0.1:8080/health
curl http://127.0.0.1:8080/courses
```

En otra terminal, producción:

```bash
kubectl -n campus-prod port-forward svc/campus-api 8081:80
curl http://127.0.0.1:8081/health
```

La interfaz de Argo CD:

```bash
kubectl -n argocd port-forward svc/argocd-server 8443:443
kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath="{.data.password}" | base64 -d; echo
```

Usuario `admin`. Abre https://localhost:8443.

Para apagar el clúster: `./scripts/down.sh`.

## Helm

`values.yaml` trae la imagen, el puerto, una réplica y recursos modestos. Cada entorno solo pisa lo suyo:

- `values-dev.yaml`: 1 réplica, `ENVIRONMENT=dev`, `LOG_LEVEL=debug`
- `values-prod.yaml`: 2 réplicas, `ENVIRONMENT=prod`, `LOG_LEVEL=warn`

Para ver el manifiesto ya combinado:

```bash
helm template campus-api charts/campus-api -f charts/campus-api/values-dev.yaml
helm template campus-api charts/campus-api -f charts/campus-api/values-prod.yaml
```

## Argo CD

`gitops/application-dev.yaml` y `gitops/application-prod.yaml` apuntan a `charts/campus-api` en `main`. Cada una pasa su archivo de override. La sincronización es automática: si alguien cambia el chart en git, Argo CD lo aplica.

## Pipeline

`.github/workflows/build-and-publish.yml` corre cuando hay un push a `main` que toca `app/` o el propio workflow.

1. Ejecuta `npm test`.
2. Publica la imagen en `ghcr.io/angeeelvega/k8s-lab` con el SHA del commit y con `latest`.
3. Deja el paquete público para que el clúster pueda bajarla.
4. Escribe ese SHA en `image.tag` dentro de `values.yaml` y hace commit.

Ese segundo commit no vuelve a disparar el pipeline, porque no toca `app/`. Argo CD ve el tag nuevo y despliega.

## API

| Método | Ruta | Respuesta |
|---|---|---|
| GET | `/health` | estado, entorno y nivel de log |
| GET | `/courses` | listado de cursos |
| GET | `/courses/:id` | un curso, o 404 |

## Desarrollo local, sin clúster

```bash
cd app
npm ci
npm test
npm start
```

El proceso queda en http://127.0.0.1:3000.

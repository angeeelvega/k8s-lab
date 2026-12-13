#!/usr/bin/env bash
# Levanta el clúster local, carga la imagen y deja Argo CD sincronizado.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CLUSTER="k8s-lab"
IMAGE="ghcr.io/angeeelvega/k8s-lab:latest"
ARGOCD_VERSION="v3.6.6"

if ! docker info >/dev/null 2>&1; then
  echo "Docker no está corriendo."
  exit 1
fi

if ! kind get clusters | grep -qx "${CLUSTER}"; then
  kind create cluster --name "${CLUSTER}"
fi

kubectl config use-context "kind-${CLUSTER}"

echo "Construyendo ${IMAGE}"
docker build -t "${IMAGE}" "${ROOT}/app"
kind load docker-image "${IMAGE}" --name "${CLUSTER}"

kubectl create namespace argocd --dry-run=client -o yaml | kubectl apply -f -
# El CRD de ApplicationSet no cabe en la anotación de kubectl apply. Server-side apply sí lo instala.
kubectl apply --server-side --force-conflicts -n argocd \
  -f "https://raw.githubusercontent.com/argoproj/argo-cd/${ARGOCD_VERSION}/manifests/install.yaml"

kubectl -n argocd rollout status deploy/argocd-server --timeout=300s
kubectl -n argocd rollout status deploy/argocd-repo-server --timeout=300s
kubectl -n argocd rollout status statefulset/argocd-application-controller --timeout=300s
kubectl wait --for=condition=Established crd/applications.argoproj.io --timeout=180s

kubectl apply -f "${ROOT}/gitops/application-dev.yaml"
kubectl apply -f "${ROOT}/gitops/application-prod.yaml"

wait_for_app() {
  local name="$1"
  local deadline=$((SECONDS + 240))
  while (( SECONDS < deadline )); do
    local health sync
    health="$(kubectl -n argocd get application "${name}" -o jsonpath='{.status.health.status}' 2>/dev/null || true)"
    sync="$(kubectl -n argocd get application "${name}" -o jsonpath='{.status.sync.status}' 2>/dev/null || true)"
    echo "${name}: sync=${sync:-pending} health=${health:-pending}"
    if [[ "${health}" == "Healthy" && "${sync}" == "Synced" ]]; then
      return 0
    fi
    sleep 5
  done
  kubectl -n argocd describe application "${name}" || true
  return 1
}

wait_for_app campus-api-dev
wait_for_app campus-api-prod

echo
echo "Listo."
echo "Dev:  kubectl -n campus-dev port-forward svc/campus-api 8080:80"
echo "Prod: kubectl -n campus-prod port-forward svc/campus-api 8081:80"
echo "Argo: kubectl -n argocd port-forward svc/argocd-server 8443:443"

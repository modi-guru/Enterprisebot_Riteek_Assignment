#!/bin/bash

set -e

echo "Checking Kind cluster..."

if ! kind get clusters | grep -q "^demo$"; then
    if lsof -i :80 >/dev/null 2>&1; then
        echo "Port 80 is already in use. Cannot create Kind cluster with ingress port mapping."
        exit 1
    fi

    kind create cluster --name demo --config kind-config.yaml
fi

if kubectl get namespace ingress-nginx > /dev/null 2>&1
then
    echo "Ingress controller already installed."
else
    echo "Installing ingress-nginx..."

    kubectl apply -f https://raw.githubusercontent.com/kubernetes/ingress-nginx/main/deploy/static/provider/kind/deploy.yaml
fi

echo "Waiting for ingress controller..."

kubectl rollout status deployment/ingress-nginx-controller \
-n ingress-nginx \
--timeout=180s

echo "Waiting for admission jobs..."

kubectl wait --for=condition=complete job/ingress-nginx-admission-create \
-n ingress-nginx --timeout=180s || true

kubectl wait --for=condition=complete job/ingress-nginx-admission-patch \
-n ingress-nginx --timeout=180s || true

echo "Giving webhook a few seconds to become ready..."
sleep 10

echo "Building Docker image..."
docker build -t pythonapp:latest ./service

echo "Loading image into Kind..."
kind load docker-image pythonapp:latest --name demo

echo "Creating namespace..."
kubectl create namespace demo --dry-run=client -o yaml | kubectl apply -f -

echo "Deploying Helm chart..."
helm upgrade --install demo ./chart --namespace demo

echo
echo "Waiting for application deployment..."

kubectl rollout status deployment/demo \
-n demo \
--timeout=180s

echo
echo "Deployment Successful!"
echo

kubectl get pods -n demo
kubectl get svc -n demo
kubectl get ingress -n demo

echo
echo "========================================="
echo "Local verification"
echo "========================================="
echo
echo "If 'demo.local' does not resolve, add the following entry to /etc/hosts:"
echo
echo "127.0.0.1 demo.local"
echo
echo "Then verify the application:"
echo
echo "curl http://demo.local/"
echo
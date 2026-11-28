# ==================================================================================================
# Allowed Commands - Containers
# ==================================================================================================

{
  readOnly = [
    "docker compose ls"
    "docker compose ps"
    "docker context ls"
    "docker image inspect"
    "docker image ls"
    "docker images"
    "docker info"
    "docker manifest inspect"
    "docker network inspect"
    "docker ps"
    "docker version"
    "docker volume ls"

    "helm dependency list"
    "helm env"
    "helm lint"
    "helm plugin list"
    "helm repo list"
    "helm search"
    "helm verify"
    "helm version"

    "podman compose ls"
    "podman compose ps"
    "podman images"
    "podman info"
    "podman ps"
    "podman version"
  ];

  mutating = [
    "docker compose config"
    "docker compose logs"
    "docker inspect"
    "docker logs"

    "kubectl config"

    "podman compose config"
    "podman compose logs"
    "podman inspect"
    "podman logs"
  ];
}

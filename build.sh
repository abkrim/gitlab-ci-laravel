#!/bin/bash

# Build script for Laravel GitLab CI Docker images
# Usage: ./build.sh [variant] [tag]

set -e

VARIANT=${1:-default}
TAG=${2:-8.3}

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# PHP version is the leading "X.Y" of TAG. Allows tags like "8.4" or
# suffixed ones such as "8.4-rc1" to still resolve to php/8.4/<variant>.
PHP_DIR="${TAG%%-*}"

if [ ! -d "php/${PHP_DIR}" ]; then
  echo -e "${RED}Error: php/${PHP_DIR} directory does not exist${NC}"
  echo "Available PHP versions: $(ls -d php/*/ 2>/dev/null | xargs -n1 basename | grep -E '^[0-9]' | tr '\n' ' ')"
  exit 1
fi

echo -e "${GREEN}Building Laravel GitLab CI Docker Image${NC}"
echo -e "${YELLOW}Variant: ${VARIANT}${NC}"
echo -e "${YELLOW}Tag: ${TAG}${NC}"
echo -e "${YELLOW}PHP dir: php/${PHP_DIR}${NC}"

case $VARIANT in
  "default")
    DOCKERFILE="php/${PHP_DIR}/Dockerfile"
    IMAGE_TAG="abkrim/laravel-gitlab-ci:${TAG}"
    ;;
  "alpine")
    DOCKERFILE="php/${PHP_DIR}/alpine/Dockerfile"
    IMAGE_TAG="abkrim/laravel-gitlab-ci:${TAG}-alpine"
    ;;
  "fpm")
    DOCKERFILE="php/${PHP_DIR}/fpm/Dockerfile"
    IMAGE_TAG="abkrim/laravel-gitlab-ci:${TAG}-fpm"
    ;;
  "fpm-min")
    DOCKERFILE="php/${PHP_DIR}/fpm-min/Dockerfile"
    IMAGE_TAG="abkrim/laravel-gitlab-ci:${TAG}-fpm-min"
    ;;
  "chromium")
    DOCKERFILE="php/${PHP_DIR}/chromium/Dockerfile"
    IMAGE_TAG="abkrim/laravel-gitlab-ci:${TAG}-chromium"
    ;;
  *)
    echo -e "${RED}Error: Unknown variant '${VARIANT}'${NC}"
    echo "Available variants: default, alpine, fpm, fpm-min, chromium"
    exit 1
    ;;
esac

if [ ! -f "${DOCKERFILE}" ]; then
  echo -e "${RED}Error: ${DOCKERFILE} not found${NC}"
  exit 1
fi

echo -e "${GREEN}Building image: ${IMAGE_TAG}${NC}"
echo -e "${GREEN}Using Dockerfile: ${DOCKERFILE}${NC}"

# Build the image
docker build -t "${IMAGE_TAG}" -f "${DOCKERFILE}" .

echo -e "${GREEN}Build completed successfully!${NC}"
echo -e "${YELLOW}Image: ${IMAGE_TAG}${NC}"

# Ask if user wants to push
read -p "Do you want to push this image to Docker Hub? (y/N): " -n 1 -r
echo
if [[ $REPLY =~ ^[Yy]$ ]]; then
    echo -e "${GREEN}Pushing to Docker Hub...${NC}"
    docker push "${IMAGE_TAG}"
    echo -e "${GREEN}Push completed!${NC}"
fi
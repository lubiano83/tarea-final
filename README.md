# Laboratorio 3 · Despliegue CI/CD en Kubernetes

**José Pablo Lubiano** · Universidad de Chile · Docker y Gestión de Contenedores

La aplicación NestJS expone `GET /lab` para comprobar que Kubernetes inyecta las variables de entorno del contenedor. Jenkins ejecuta las pruebas, publica la imagen en Docker Hub y actualiza las dos réplicas del Deployment.

**Resultado de la ejecución documentada** · [Jenkins](pipeline.log) terminó con `Finished: SUCCESS` para el commit `6fac4ec`. Pasaron las cinco pruebas unitarias, se completó el despliegue y los [dos pods](evidencias/03-pods.txt) quedaron en estado `Running`, con cero reinicios.

## 1. Reproducir el despliegue local

Desde la raíz de `lab3`, con Docker Desktop, Kubernetes habilitado, `kubectl` y `curl`, comprobar el contexto local. El clúster usado fue `docker-desktop`. Para probar la imagen publicada basta con tener acceso de lectura a Docker Hub.

```bash
kubectl config current-context
kubectl cluster-info
kubectl get nodes
kubectl apply -f entrega.yaml
kubectl rollout status deployment/app-jose-pablo-lubiano -n ns-jose-pablo-lubiano --timeout=180s
kubectl get pods,svc -n ns-jose-pablo-lubiano
```

[entrega.yaml](entrega.yaml) crea los siguientes recursos.

| Recurso | Nombre | Función |
|---|---|---|
| Namespace | `ns-jose-pablo-lubiano` | Agrupa los recursos de la aplicación |
| ConfigMap | `config-jose-pablo-lubiano` | Define `AMBIENTE` |
| Secret | `secret-jose-pablo-lubiano` | Define una `API_KEY` ficticia |
| Deployment | `app-jose-pablo-lubiano` | Mantiene dos réplicas e inyecta las variables mediante `envFrom` |
| Service | `svc-jose-pablo-lubiano` | Dirige el tráfico del puerto 80 al 3000 de los pods por la etiqueta `app` |

### Probar el endpoint

En la primera terminal, dejar el siguiente proceso activo.

```bash
kubectl port-forward svc/svc-jose-pablo-lubiano 8080:80 -n ns-jose-pablo-lubiano
```

En una segunda terminal, ejecutar la consulta.

```bash
curl http://localhost:8080/lab
```

[Respuesta obtenida](evidencias/10-curl.txt)

```json
{"AMBIENTE":"desarrollo","API_KEY":"prueba123"}
```

La ruta y la evidencia de `printenv` muestran la clave de prueba. Usar solo datos ficticios. Si el despliegue reemplaza el pod al que estaba conectado el túnel, volver a iniciar el `port-forward`. Para cerrarlo, pulsar Ctrl+C.

## 2. Construir y publicar la imagen

El [Dockerfile](Dockerfile) usa Node.js 24 Alpine en tres etapas. La primera compila la aplicación con pnpm, la segunda instala las dependencias de producción y la tercera ejecuta `node dist/main.js` con el usuario `node`.

| Registro | Imagen publicada | Método |
|---|---|---|
| [Docker Hub](https://hub.docker.com/r/lubiano83/tarea-final/tags) | `lubiano83/tarea-final:jose-pablo-lubiano` | BuildKit desde Jenkins |
| [GitHub Container Registry](https://github.com/users/lubiano83/packages/container/package/tarea-final) | `ghcr.io/lubiano83/tarea-final:jose-pablo-lubiano` | Publicación manual |

Para repetir la publicación se necesitan permisos de escritura en ambos registros. Si se usa otra cuenta, adaptar también las referencias en el Deployment y el Jenkinsfile.

```bash
docker build -t lubiano83/tarea-final:jose-pablo-lubiano .
docker login
docker push lubiano83/tarea-final:jose-pablo-lubiano
docker tag lubiano83/tarea-final:jose-pablo-lubiano ghcr.io/lubiano83/tarea-final:jose-pablo-lubiano
docker login ghcr.io -u lubiano83
docker push ghcr.io/lubiano83/tarea-final:jose-pablo-lubiano
```

El Deployment usa el tag personalizado de Docker Hub. Las ejecuciones posteriores del pipeline actualizan únicamente ese registro. Para sincronizar GHCR se debe volver a etiquetar y publicar la imagen correspondiente.

## 3. Ejecutar el pipeline de Jenkins

El entorno de clases tiene Jenkins instalado en el namespace `jenkins`, con los plugins Kubernetes, Pipeline y Git. La dirección local es [jenkins.local](http://jenkins.local/). El controlador debe poder crear pods de agentes en ese namespace.

1. Crear primero los recursos de la sección 1. El pipeline actualiza un Deployment existente.
2. Verificar que existan la cuenta de servicio `jenkins` y el Secret `regcred-dh` de tipo `kubernetes.io/dockerconfigjson` con permisos de publicación en Docker Hub. El Secret se reutiliza del entorno de clases y se monta como archivo de solo lectura en BuildKit.
3. Aplicar [rbac.yaml](rbac.yaml) desde una cuenta administradora del laboratorio y verificar el permiso de actualización.

```bash
kubectl get serviceaccount jenkins -n jenkins
kubectl get secret regcred-dh -n jenkins
kubectl apply -f rbac.yaml
kubectl auth can-i patch deployments --as=system:serviceaccount:jenkins:jenkins -n ns-jose-pablo-lubiano
```

El resultado esperado de la última consulta es `yes`. El RoleBinding enlaza esa cuenta con el Role `dev-jose-pablo-lubiano` en el namespace de la aplicación.

4. Configurar una tarea **Multibranch Pipeline** llamada `tarea-final`, con Git como fuente, el [repositorio del proyecto](https://github.com/lubiano83/tarea-final.git), la rama `main` y la ruta `Jenkinsfile`. Si el repositorio requiere autenticación, seleccionar una credencial de lectura en Jenkins.
5. Escanear las ramas y abrir la salida de consola de la ejecución de `main`. Si el commit ya se procesó, ejecutar la rama manualmente.

Jenkins lee [agent.yaml](agent.yaml) y crea un pod temporal con los tres contenedores de trabajo y el agente de conexión `jnlp`. Jenkins administra este pod directamente.

| Etapa del [Jenkinsfile](Jenkinsfile) | Contenedor | Operación |
|---|---|---|
| `install` | `node-tool` | Activa Corepack e instala dependencias respetando el lockfile |
| `test` | `node-tool` | Ejecuta ESLint y Jest |
| `build` | `node-tool` | Compila NestJS con `pnpm build` |
| `push` | `buildkit` | Construye la imagen desde el Dockerfile y publica en Docker Hub |
| `deploy` | `kubectl-tool` | Actualiza la referencia de imagen, reinicia el Deployment y espera hasta 180 segundos |

Como la etiqueta se reutiliza, `kubectl rollout restart` fuerza la renovación de los pods. Con `imagePullPolicy: Always`, Kubernetes consulta el registro al iniciar cada contenedor. Tras el despliegue, repetir la prueba de la sección 1.

## 4. Evidencias

| Verificación | Archivos |
|---|---|
| Clúster local | [Cluster info](evidencias/01-cluster-info.txt) · [Nodos](evidencias/02-nodes.txt) |
| Aplicación | [Pods](evidencias/03-pods.txt) · [Deployment](evidencias/04-deployment.txt) · [Service](evidencias/05-service.txt) |
| Configuración | [Logs](evidencias/06-logs.txt) · [Variables](evidencias/07-printenv.txt) · [ConfigMap](evidencias/08-configmap.txt) · [Secret](evidencias/09-secret.txt) |
| Acceso local | [Port-forward](evidencias/11-port-forward.txt) · [Respuesta de curl](evidencias/10-curl.txt) |
| Automatización | [Log completo del pipeline](pipeline.log) |

Las evidencias se recopilaron durante la prueba manual y después de ejecutar Jenkins. Los nombres de los pods cambian con cada despliegue.

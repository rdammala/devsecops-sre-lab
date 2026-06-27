# Prerequisites (install once — all free)

```powershell
winget install -e --id Git.Git
winget install -e --id GitHub.cli
winget install -e --id Hashicorp.Terraform
winget install -e --id Kubernetes.kind
winget install -e --id Kubernetes.kubectl
winget install -e --id Helm.Helm
winget install -e --id Docker.DockerDesktop   # or Rancher Desktop (fully OSS)
winget install -e --id Python.Python.3.12
# Ansible (run under WSL):
wsl --install -d Ubuntu     # then: sudo apt install -y ansible
```

Verify:

```powershell
git --version; terraform -v; kind version; kubectl version --client; helm version; docker --version; python --version
```

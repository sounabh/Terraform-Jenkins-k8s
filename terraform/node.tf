
# SERVER2: NODE-SERVER (Docker + Kubernetes)

# STEP1: CREATING A SECURITY GROUP FOR DOCKER-K8S

resource "aws_security_group" "node_server_security_group" {
  name        = "my-security-group4"
  description = "Allow K8s ports"

  # SSH Inbound Rules
  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    from_port   = 6443
    to_port     = 6443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    from_port   = 8001
    to_port     = 8001
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    from_port   = 8080
    to_port     = 8080
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    from_port   = 10250
    to_port     = 10250
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    from_port   = 30000
    to_port     = 32767
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  # SSH Outbound Rules
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}


# STEP2: CREATE K8S EC2 INSTANCE

resource "aws_instance" "k8s_server_instance" {
  ami                    = "ami-0e3c0368ae603fc18"
  instance_type          = "c7i-flex.large"
  vpc_security_group_ids = [aws_security_group.node_server_security_group.id]
  key_name               = "terra"

  # EBS Volume
  root_block_device {
    volume_size = 30
    volume_type = "gp3"
  }

  tags = {
    Name = "NODE-SERVER"
  }


  # STEP3: INSTALL DOCKER AND KUBERNETES USING USER DATA

 
  user_data = <<-USER_DATA
    #!/bin/bash
    set -euxo pipefail

    exec > >(tee -a /var/log/user-data-install.log) 2>&1

    # UPDATE UBUNTU
    apt-get update -y
    apt-get upgrade -y

    # INSTALL REQUIRED PACKAGES
    apt-get install -y ca-certificates curl gpg apt-transport-https conntrack socat

    # DISABLE SWAP
    swapoff -a
    sed -i '/ swap / s/^/#/' /etc/fstab

    # LOAD REQUIRED KERNEL MODULES
    cat <<EOF > /etc/modules-load.d/k8s.conf
    overlay
    br_netfilter
    EOF

    modprobe overlay
    modprobe br_netfilter

    # CONFIGURE KUBERNETES NETWORKING
    cat <<EOF > /etc/sysctl.d/k8s.conf
    net.bridge.bridge-nf-call-iptables = 1
    net.bridge.bridge-nf-call-ip6tables = 1
    net.ipv4.ip_forward = 1
    EOF

    sysctl --system

    # INSTALL DOCKER

    install -m 0755 -d /etc/apt/keyrings

    curl -fsSL https://download.docker.com/linux/ubuntu/gpg \
      -o /etc/apt/keyrings/docker.asc

    chmod a+r /etc/apt/keyrings/docker.asc

    # LOAD UBUNTU CODENAME (FIXED)
    . /etc/os-release
    DOCKER_CODENAME="$${UBUNTU_CODENAME:-$${VERSION_CODENAME:-resolute}}"

    cat <<EOF > /etc/apt/sources.list.d/docker.sources
    Types: deb
    URIs: https://download.docker.com/linux/ubuntu
    Suites: $${DOCKER_CODENAME}
    Components: stable
    Architectures: amd64
    Signed-By: /etc/apt/keyrings/docker.asc
    EOF

    apt-get update -y

    apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin

    # CONFIGURE DOCKER CGROUP DRIVER
    mkdir -p /etc/docker

    cat <<EOF > /etc/docker/daemon.json
    {
      "exec-opts": ["native.cgroupdriver=systemd"],
      "log-driver": "json-file",
      "log-opts": {
        "max-size": "100m"
      },
      "storage-driver": "overlay2"
    }
    EOF

    systemctl enable --now docker
    systemctl restart docker

    usermod -aG docker ubuntu

    # VERIFY DOCKER
    docker --version
    systemctl is-active docker

    # INSTALL CRI-DOCKERD

    cd /tmp

    curl -fL https://github.com/Mirantis/cri-dockerd/releases/download/v0.4.11/cri-dockerd-0.4.11.amd64.tgz \
      -o cri-dockerd.tgz

    tar -xzf cri-dockerd.tgz

    install -o root -g root -m 0755 \
      cri-dockerd/cri-dockerd /usr/local/bin/cri-dockerd

    # DOWNLOAD OFFICIAL SYSTEMD FILES
    curl -fsSL \
      https://raw.githubusercontent.com/Mirantis/cri-dockerd/v0.4.11/packaging/systemd/cri-docker.service \
      -o /etc/systemd/system/cri-docker.service

    curl -fsSL \
      https://raw.githubusercontent.com/Mirantis/cri-dockerd/v0.4.11/packaging/systemd/cri-docker.socket \
      -o /etc/systemd/system/cri-docker.socket

    # UPDATE BINARY PATH
    sed -i 's,/usr/bin/cri-dockerd,/usr/local/bin/cri-dockerd,' \
      /etc/systemd/system/cri-docker.service

    systemctl daemon-reload
    systemctl enable --now cri-docker.socket

    # VERIFY CRI-DOCKERD
    systemctl is-active cri-docker.socket
    /usr/local/bin/cri-dockerd --version

    # INSTALL KUBERNETES v1.38

    install -m 0755 -d /etc/apt/keyrings

    curl -fsSL https://pkgs.k8s.io/core:/stable:/v1.38/deb/Release.key \
      | gpg --dearmor -o /etc/apt/keyrings/kubernetes-apt-keyring.gpg

    chmod 644 /etc/apt/keyrings/kubernetes-apt-keyring.gpg

    echo 'deb [signed-by=/etc/apt/keyrings/kubernetes-apt-keyring.gpg] https://pkgs.k8s.io/core:/stable:/v1.38/deb/ /' \
      > /etc/apt/sources.list.d/kubernetes.list

    apt-get update -y

    apt-get install -y kubelet kubeadm kubectl

    apt-mark hold kubelet kubeadm kubectl

    systemctl enable --now kubelet

    # INITIALIZE KUBERNETES CONTROL PLANE

    kubeadm init \
      --pod-network-cidr=10.244.0.0/16 \
      --cri-socket=unix:///run/cri-dockerd.sock

    # CONFIGURE KUBECTL FOR UBUNTU USER

    mkdir -p /home/ubuntu/.kube

    cp /etc/kubernetes/admin.conf /home/ubuntu/.kube/config

    chown -R ubuntu:ubuntu /home/ubuntu/.kube

    # INSTALL FLANNEL NETWORK PLUGIN

    export KUBECONFIG=/etc/kubernetes/admin.conf

    kubectl apply -f https://github.com/flannel-io/flannel/releases/latest/download/kube-flannel.yml

    # ALLOW WORKLOADS ON SINGLE-NODE CLUSTER

    kubectl taint nodes --all node-role.kubernetes.io/control-plane-

    # INSTALLATION COMPLETE

    echo "DOCKER AND KUBERNETES INSTALLATION COMPLETED"

  USER_DATA

}


# STEP4: OUTPUT PUBLIC IP OF EC2 INSTANCE

output "NODE_SERVER_PUBLIC_IP" {
  value = aws_instance.k8s_server_instance.public_ip
}


# STEP5: OUTPUT PRIVATE IP OF EC2 INSTANCE

output "NODE_SERVER_PRIVATE_IP" {
  value = aws_instance.k8s_server_instance.private_ip
}


# SERVER1: 'MASTER-SERVER' (with Jenkins, Maven, Docker, Ansible, Trivy)

# STEP1: CREATING A SECURITY GROUP FOR JENKINS SERVER
# Description: Allow SSH, HTTP, HTTPS, 8080, 8081

resource "aws_security_group" "master_server_security_group" {
  name        = "my-security-group1"
  description = "Allow SSH, HTTP, HTTPS, 8080 for Jenkins & Maven"

  # SSH Inbound Rules
  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  #http
  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  #https
  ingress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  #jenkins
  ingress {
    from_port   = 8080
    to_port     = 8080
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  #additonal
  ingress {
    from_port   = 8081
    to_port     = 8081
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


# STEP2: CREATE AN JENKINS EC2 INSTANCE USING EXISTING PEM KEY
# Note: i. First create a pem-key manually from the AWS console
#       ii. Copy it in the same directory as your terraform code

resource "aws_instance" "jenkins_ec2_instance" {
  ami                    = "ami-0e3c0368ae603fc18"
  instance_type          = "c7i-flex.large"
  vpc_security_group_ids = [aws_security_group.master_server_security_group.id]
  key_name               = "terra"

  # Consider EBS volume 30GB
  root_block_device {
    volume_size = 30
    volume_type = "gp3"
  }

  tags = {
    Name = "MASTER-SERVER"
  }

  # Install Java and Maven
  user_data = <<-EOF
    #!/bin/bash
    set -eux

    # Wait for 1min before EC2 initialization
    sleep 60

    # Update packages and install dependencies
    apt-get update -y
    apt-get install -y wget curl ca-certificates fontconfig gnupg openjdk-25-jdk

    # Install Latest Apache Maven
    cd /opt
    wget https://dlcdn.apache.org/maven/maven-3/3.10.3/binaries/apache-maven-3.10.3-bin.tar.gz
    tar -xzf apache-maven-3.10.3-bin.tar.gz
    ln -sfn /opt/apache-maven-3.10.3 /opt/maven
    ln -sfn /opt/maven/bin/mvn /usr/local/bin/mvn
    rm apache-maven-3.10.3-bin.tar.gz
  EOF


  # STEP3: USING REMOTE-EXEC PROVISIONER TO INSTALL TOOLS

  provisioner "remote-exec" {

    # ESTABLISHING SSH CONNECTION WITH EC2
    connection {
      type        = "ssh"
      private_key = file("./terra.pem")
      user        = "ubuntu"
      host        = self.public_ip
    }

    inline = [

      # wait for 200sec before EC2 initialization
      "sleep 200",

      # Install Git
      "sudo apt-get update -y",
      "sudo apt-get install -y git",

      # Install Jenkins (Latest LTS)
      # REF: https://www.jenkins.io/doc/book/installing/linux/
      "sudo wget -O /usr/share/keyrings/jenkins-keyring.asc https://pkg.jenkins.io/debian-stable/jenkins.io-2026.key",
      "echo 'deb [signed-by=/usr/share/keyrings/jenkins-keyring.asc] https://pkg.jenkins.io/debian-stable binary/' | sudo tee /etc/apt/sources.list.d/jenkins.list",
      "sudo apt-get update -y",
      "sudo apt-get install -y jenkins",
      "sudo systemctl enable jenkins",
      "sudo systemctl start jenkins",

      # Install Docker (Latest Stable)
      # REF: https://docs.docker.com/engine/install/ubuntu/
      "sudo install -m 0755 -d /etc/apt/keyrings",
      "sudo curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc",
      "sudo chmod a+r /etc/apt/keyrings/docker.asc",
      "echo \"deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu $(. /etc/os-release && echo $VERSION_CODENAME) stable\" | sudo tee /etc/apt/sources.list.d/docker.list > /dev/null",
      "sudo apt-get update -y",
      "sudo apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin",
      "sudo systemctl enable docker",
      "sudo systemctl start docker",

      # Add Jenkins user to Docker group
      "sudo usermod -aG docker jenkins",
      "sudo systemctl restart jenkins",

      # Install Trivy (Latest Stable)
      # REF: https://trivy.dev/docs/latest/getting-started/installation/
      "wget -qO - https://aquasecurity.github.io/trivy-repo/deb/public.key | gpg --dearmor | sudo tee /usr/share/keyrings/trivy.gpg > /dev/null",
      "echo 'deb [signed-by=/usr/share/keyrings/trivy.gpg] https://aquasecurity.github.io/trivy-repo/deb generic main' | sudo tee /etc/apt/sources.list.d/trivy.list",
      "sudo apt-get update -y",
      "sudo apt-get install -y trivy",

      # Install Ansible (Latest Stable)
      # REF: https://docs.ansible.com/projects/ansible/latest/installation_guide/intro_installation.html
      "sudo apt-get install -y pipx",
      "sudo pipx install --global --include-deps ansible",

    ]
  }
}


# STEP3: OUTPUT PUBLIC IP OF EC2 INSTANCE

output "ACCESS_YOUR_JENKINS_HERE" {
  value = "http://${aws_instance.jenkins_ec2_instance.public_ip}:8080"
}

output "Jenkins_Initial_Password" {
  value = "sudo cat /var/lib/jenkins/secrets/initialAdminPassword"
}


# STEP4: OUTPUT PUBLIC IP OF EC2 INSTANCE

output "MASTER_SERVER_PUBLIC_IP" {
  value = aws_instance.jenkins_ec2_instance.public_ip
}


# STEP5: OUTPUT PRIVATE IP OF EC2 INSTANCE

output "MASTER_SERVER_PRIVATE_IP" {
  value = aws_instance.jenkins_ec2_instance.private_ip
}

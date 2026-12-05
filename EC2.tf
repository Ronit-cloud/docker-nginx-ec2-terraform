#Keypair 

resource "aws_key_pair" "my_key" {
  key_name   = "production-key"
  public_key = file("key-pair.pub")

}

#Default VPC
resource "aws_default_vpc" "default" {

}

#Security group

resource "aws_security_group" "my_security_group" {
  name = local.sg_group
  vpc_id = aws_default_vpc.default.id

  ingress {
    protocol  = "tcp"
    from_port = 80
    to_port   = 80
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    protocol = "tcp"
    from_port = 22
    to_port = 22
    cidr_blocks = ["0.0.0.0/0"]
  }


  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}



//EC2 instance
resource "aws_instance" "my_instance" {
    key_name = aws_key_pair.my_key.key_name
    security_groups = [aws_security_group.my_security_group.name]
    ami = "ami-09a2f74ce8538e414"
    instance_type = "t3.micro"
    user_data = local.user_data
    tags = {
        Name = local.name
        environment = "docker"
    }
}
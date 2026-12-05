output docker_instance_ip {
    value = aws_instance.my_instance.public_ip
}

output docker_instance_dns {
    value = aws_instance.my_instance.public_dns
}
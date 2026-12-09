provider "aws" {
    region = var.region
}

#Crear el sg de Ec2
resource "aws_security_group" "mi-sg-ec2" {
    name       = "mi-sg-terraform-ec2"                      #nombre del security group
    description = "SG para mi instancia ec2 desde terraform"#descripcion del security group
    vpc_id     = "vpc-0e8eef941e0d368ae"                      #ID del VPC donde se creará el security group
}

#Crear el sg de ELB
resource "aws_security_group" "mi-sg-elb-2" {
  name        = "mi-security-group-terraform-elb"                   
  description = "Security group para mi load balancer de Terraform" 
  vpc_id      = "vpc-0e8eef941e0d368ae"                             
}

//Regla de entrada SG EC2

//regla de entrada HTTP
resource "aws_vpc_security_group_ingress_rule" "ingress-http-rule" {
    security_group_id = aws_security_group.mi-sg-ec2.id
    referenced_security_group_id = aws_security_group.mi-sg-elb-2.id
    ip_protocol        = "tcp"
    from_port         = 80
    to_port           = 80
}
//regla de entrada SSH opcional

//Reglas de salida SG EC2
//regla salida a internet
resource "aws_vpc_security_group_egress_rule" "egress-all-rule" {
    security_group_id = aws_security_group.mi-sg-ec2.id
    ip_protocol        = "-1"
    cidr_ipv4         = "0.0.0.0/0"
}

//Reglas de entrada SG ELB
//Regla de entrada HTTP
resource "aws_vpc_security_group_ingress_rule" "ingress-http-rule-elb" {
    security_group_id = aws_security_group.mi-sg-elb-2.id
    ip_protocol        = "tcp"
    from_port         = 80
    to_port           = 80
    cidr_ipv4         = "0.0.0.0/0"
}

//Reglas de salida SG ELB

//Regla de salida HTTP hacia las instancias EC2
resource "aws_vpc_security_group_egress_rule" "egress-http-rule-elb" {
    security_group_id = aws_security_group.mi-sg-elb-2.id
    referenced_security_group_id = aws_security_group.mi-sg-ec2.id
    ip_protocol        = "tcp"
    from_port         = 80
    to_port           = 80
 }

//creacion de las 3 instnancias EC2
resource "aws_instance" "mi-instancia-ec2" {
    count = 3
    ami = "ami-03131b864b200af53"
    instance_type = "t2.micro"
    key_name = "mi-clave"
    vpc_security_group_ids = [aws_security_group.mi-sg-ec2.id]
    user_data = <<-EOF
                dnf update -y
                dnf install -y httpd
                systemctl enable --now httpd
                
                # Declarar las variables
                IP=$(hostname -I)
                USUARIO=$(whoami)
                HOSTNAME=$(hostname)
                FECHA=$(date)
                
                # Pagina HTML (quitamos las comillas simples de EOF)
                cat > /var/www/html/index.html <<EOF
                <!DOCTYPE html>
                <html lang="es">
                <head>
                <meta charset="UTF-8">
                <title>Mi primera instancia EC2</title>
                </head>
                <body>
                <h1>Bienvenidos a AWS</h1>
                <h1>IP: $IP</h1>
                <h1>Usuario: $USUARIO</h1>
                <h1>Hostname: $HOSTNAME</h1>
                <h1>Fecha: $FECHA</h1>
                </body>
                </html>
            EOF
    tags = {
        Name = "Mi-instancia-EC2-${count.index + 1}"
     }
}

//Crear el ALB
resource "aws_lb" "mi-alb" {
  name               = "mi-alb-terraform"
  internal           = false  //cuando pongo false es un balanceador publico, true es un balanceador interno o privado
  load_balancer_type = "application"
  ip_address_type   = "ipv4"
  security_groups    = [aws_security_group.mi-sg-elb-2.id] //sg asociado a mi load balancer
  subnets            = ["subnet-029c79591a134f916","subnet-0bf3662f807618907","subnet-052ac8cf87f05e537","subnet-094d5b2a02a0dd879","subnet-04749929d6fe4a69f","subnet-024890260fa4bba1d"] 
  tags = {
    Name = "mi-alb-terraform"
  }
}

//Crear el target group
resource "aws_lb_target_group" "mi-target-group" {
  name     = "mi-target-group-terraform"
  port     = 80 //protocolo con el que se comunica con las instancias EC2
  protocol = "HTTP"
  protocol_version = "HTTP1"
  target_type = "instance" //tipo de target, puede ser ip o instance
  //vpc donde se encutran las instancias ec2
  vpc_id   = "vpc-0e8eef941e0d368ae"
  load_balancing_algorithm_type = "round_robin"
  //health check
    health_check {
        //habilitar health check
        enabled = true
        //protocolo de health check
        protocol = "HTTP"
        //puerto
        port = 80
        path = "/"
        //intervalo de tiempo que se demora en preguntar entre health checks
        interval = 30
        //tiempo max de espera para recibir respuesta del health check  
        timeout = 5

        healthy_threshold = 2 //numero de respuestas exitosas para considerar la instancia como saludable
        unhealthy_threshold = 2 //numero de respuestas fallidas para considerar la instancia como no saludable
        matcher = "200" //codigo que espero que me responda para declararlo como valido
    }
    tags = {
        Name = "mi-target-group-terraform"
    }
}

//Asociar las instancias al target group
resource "aws_lb_target_group_attachment" "mi-target-group-attachment" {
  count = 3
  //identificador ARN del target group
  target_group_arn = aws_lb_target_group.mi-target-group.arn//target group arn es un identificador de mi target group, es unico y lo genera terraform
  //identificador de la instancia ec2 que quiero asociar al target group
  target_id        = aws_instance.mi-instancia-ec2[count.index].id
  //puerto donde estan escuchando las instancias ec2, tiene que ser el mismo del target group
  port             = 80
}

//Crear el listener del ALB
//por donde va a escuchar el balanceador
resource "aws_lb_listener" "mi-listener" {
  load_balancer_arn = aws_lb.mi-alb.arn
  //puerto donde va a escuchar el listener
  port              = 80
  protocol          = "HTTP"
  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.mi-target-group.arn
  }
}
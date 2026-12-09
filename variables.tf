variable "region" {  
  description = "Region de AWS"
  type        = string
  default     = "us-east-1"
}

variable "ami_id" {
  description = "ID de la AMI"
  type        = string
  default     = "ami-03131b864b200af53"
}

variable "tipo_instancia" {
  description = "Tipo de instancia"
  type        = string
  default     = "t2.micro"
}

variable "nombre_llave" {
  description = "Nombre de la llave"
  type        = string
  default     = "mi-clave"
}

variable "canitidad_instancias" {
  description = "Cantidad de instancias"
  type        = number
  default     = 3
}
---
description: Estructura de los packages de los proyectos de Java.
---

La estructura de packages de los proyectos en Java tiene que ser la siguiente:

Nombre del package: cat.politecnicllevant.videoteca

Estructura de carpetas dentro del package cat.politecnicllevant.videoteca:

controller: Controladores del proyecto donde irán todos los endpoints. Nomenclatura: XXXController.java
domain: Dominio del proyecto. Nomenclatura: xxx
service: Servicios del proyecto. NOmenclatura XXXService.java
util: Clases de utilidades varias y transversales del proyecto.
dto: DTOs del proyecto. Nomenclatura: XXXDto.java
repository: Repositorios del proyecto. Nomenclatura: XXXRepository.java
entity: Entidades de persistencia en la base de datos del proyecto. Nomenclatura: XXXEntity
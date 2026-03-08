Create table universidad.Cuatrimestre (
    idCuatrimestre int not null,
    nombre varchar(50),
    fechaInicio date,
    fechaFin date,
    constraint pk_cuatrimestre primary key (idCuatrimestre)
)

Create table universidad.Factura (
    idFactura int not null,
    idEstudiante int,
    mes int,
    anio int,
    fechaEmision date,
    fechaVencimiento date,
    montoTotal int,
    estadoPago bit,
    constraint pk_factura primary key (idFactura),
    constraint fk_factura_estudiante foreign key (idEstudiante) references universidad.Estudiante
)

Create table universidad.Cuota (
    idCuota int not null,
    idEstudiante int,
    idCuatrimestre int,
    idFactura int,
    mes int,
    monto int,
    fechaVencimiento date,
    estadoPago bit,
    constraint pk_cuota primary key (idCuota),
    constraint fk_cuota_estudiante foreign key (idEstudiante) references universidad.Estudiante,
    constraint fk_cuota_cuatrimestre foreign key (idCuatrimestre) references universidad.Cuatrimestre,
    constraint fk_cuota_factura foreign key (idFactura) references universidad.Factura
)

Create table universidad.Matriculacion (
    idMatricula int not null,
    idEstudiante int,
    anio int,
    fechaPago date,
    monto int,
    estadoPago bit,
    constraint pk_matricula primary key (idMatricula),
    constraint fk_matricula_estudiante foreign key (idEstudiante) references universidad.Estudiante
)

Create table universidad.CuentaCorriente (
    idMovimiento int not null,
    idEstudiante int,
    fecha date,
    concepto varchar(50),
    monto int,
    estado varchar(50),
    constraint pk_cuenta primary key (idMovimiento),
    constraint fk_cuenta_estudiante foreign key (idEstudiante) references universidad.Estudiante
)

create table universidad.InteresPorMora (
    anioCarrera int,
    porcentajeInteres float,
    constraint pk_interes primary key (anioCarrera)
)

create table universidad.ItemFactura (
    idFactura int,
    idCurso int,
    constraint fk_item_factura foreign key (idFactura) references universidad.Factura,
    constraint fk_item_curso foreign key (idCurso) references universidad.Cursos
)
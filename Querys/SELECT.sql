--- 1.Crear un procedimiento almacenado (uno para cada uno) para cargar datos los conceptos de alumnos, materias, cursos, profesores, cuatrimestres e intereses por mora (este solo carga un registro para cada a�o de la carrera, si el a�o existe se actualiza.)

---cargar estudiante------
CREATE OR ALTER PROCEDURE universidad.CargarEstudiante
    @idEstudiante INT,
    @nombre VARCHAR(50),
    @apellido VARCHAR(50),
    @email VARCHAR(100),
    @anioIngreso DATE
AS
BEGIN
    INSERT INTO universidad.Estudiante (idEstudiante, nombre, apellido, email, anioIngreso)
    VALUES (@idEstudiante, @nombre, @apellido, @email, @anioIngreso);
END;

----Cargar profesor---------
CREATE OR ALTER PROCEDURE universidad.CargarProfesor
    @idProfesor INT,
    @nombre VARCHAR(50),
    @apellido VARCHAR(50),
    @especialidad VARCHAR(100)
AS
BEGIN
    INSERT INTO universidad.Profesor (idProfesor, nombre, apellido, especialidad)
    VALUES (@idProfesor, @nombre, @apellido, @especialidad);
END;

----Cargar materia-------
CREATE OR ALTER PROCEDURE universidad.CargarMateria
    @idMateria INT,
    @nombreMateria VARCHAR(100),
    @creditos INT,
    @costoCursoMensual DECIMAL(10,2)
AS
BEGIN
    INSERT INTO universidad.Materias (idMateria, nombreMateria, creditos, costoCursoMensual)
    VALUES (@idMateria, @nombreMateria, @creditos, @costoCursoMensual);
END;

-------Cargar curso----
CREATE OR ALTER PROCEDURE universidad.CargarCurso
    @idCurso INT,
    @nombreCurso VARCHAR(100),
    @descripcion VARCHAR(200),
    @anio INT,
    @idMateria INT,
    @idProfesor INT
AS
BEGIN
    INSERT INTO universidad.Cursos (idCurso, nombreCurso, descripcion, anio, idMateria, idProfesor)
    VALUES (@idCurso, @nombreCurso, @descripcion, @anio, @idMateria, @idProfesor);
END;

-------Cargar cuatrimestre----
CREATE OR ALTER PROCEDURE universidad.CargarCuatrimestre
    @idCuatrimestre INT,
    @nombre VARCHAR(50),
    @fechaInicio DATE,
    @fechaFin DATE
AS
BEGIN
    INSERT INTO universidad.Cuatrimestre (idCuatrimestre, nombre, fechaInicio, fechaFin)
    VALUES (@idCuatrimestre, @nombre, @fechaInicio, @fechaFin);
END;

--------Cargar Interes por mora-------
CREATE OR ALTER PROCEDURE universidad.CargarInteresPorMora
    @anioCarrera INT,
    @porcentajeInteres DECIMAL(5,2)
AS
BEGIN
    IF EXISTS (SELECT * FROM universidad.InteresPorMora WHERE anioCarrera = @anioCarrera) 
        UPDATE universidad.InteresPorMora                                                  
        SET porcentajeInteres = @porcentajeInteres
        WHERE anioCarrera = @anioCarrera;
    ELSE                                                                                 
        INSERT INTO universidad.InteresPorMora (anioCarrera, porcentajeInteres)
        VALUES (@anioCarrera, @porcentajeInteres);
END;

--2. Crear un procedimiento que permita dar de baja a un alumno. El mismo debe
--contemplar que la cuenta corriente este en cero para hacerlo. No debe
--borrarse el historial del alumno, solo indicar que esta de baja.
CREATE or ALTER PROCEDURE  DarDeBajaEstudiante
    @idEstudiante INT
AS
BEGIN
    DECLARE @saldoTotal DECIMAL(10,2)

    SELECT @saldoTotal = ISNULL(SUM(monto), 0)
    FROM universidad.CuentaCorriente
    WHERE idEstudiante = @idEstudiante

    IF @saldoTotal <= 0
        BEGIN
            UPDATE universidad.Estudiante
            SET estado = 'BAJA'
            WHERE idEstudiante = @idEstudiante

            PRINT 'Alumno dado de baja correctamente.'
        END
    ELSE
        BEGIN
            PRINT 'el alumno tiene saldo pendiente.'
        END
END

--3. Crear un procedimiento que permita volver a dar de alta a un alumno
CREATE OR ALTER PROCEDURE universidad.DarDeAltaEstudiante
    @idEstudiante INT
AS
BEGIN
    IF EXISTS (SELECT 1 FROM universidad.Estudiante WHERE idEstudiante = @idEstudiante)
    BEGIN
        UPDATE universidad.Estudiante
        SET estado = 'ACTIVO'
        WHERE idEstudiante = @idEstudiante;

        PRINT 'Alumno dado de alta';
    END
    ELSE
    BEGIN
        PRINT 'No existe un alumno con ese id';
    END
END;

-- Procedimiento 4 (Matricular alumno)
CREATE PROCEDURE sp_MatricularAlumno
    @idEstudiante INT,
    @anio INT
AS
BEGIN
    DECLARE @montoMatricula INT;
    DECLARE @fechaHoy DATE;
    DECLARE @mes INT;
    DECLARE @idFactura INT;
    DECLARE @vto DATE;

    SET @montoMatricula = 25000;
    SET @fechaHoy = GETDATE();
    SET @mes = MONTH(@fechaHoy);
    SET @vto = DATEADD(DAY, 15, @fechaHoy);

    -- registrar matr�cula (queda pendiente por defecto)
    INSERT INTO universidad.Matriculacion (idEstudiante, anio, fechaPago, monto, estadoPago)
    VALUES (@idEstudiante, @anio, @fechaHoy, @montoMatricula, 'PENDIENTE');

    PRINT 'Matricula registrada (pendiente).';

    -- factura por la matr�cula
    INSERT INTO universidad.Factura (idEstudiante, mes, anio, fechaEmision, fechaVencimiento, montoTotal, estadoPago)
    VALUES (@idEstudiante, @mes, @anio, @fechaHoy, @vto, @montoMatricula, 'PENDIENTE');

    -- ineficiencia aceptable: buscamos ultimo id (a ojo)
    SET @idFactura = (SELECT MAX(idFactura) FROM universidad.Factura);

    -- cargo en cuenta corriente (negativo)
    INSERT INTO universidad.CuentaCorriente (idEstudiante, fecha, concepto, monto, estado)
    VALUES (
        @idEstudiante,
        @fechaHoy,
        'Cargo factura #' + CAST(@idFactura AS VARCHAR(10)) + ' ' + CAST(@mes AS VARCHAR(2)) + '/' + CAST(@anio AS VARCHAR(4)),
        -@montoMatricula,
        'APLICADO'
    );

    PRINT 'Factura y cargo en cuenta corriente generados.';
END
GO

-- Procedimiento 5 (Inscribir alumno)
CREATE PROCEDURE sp_InscribirAlumno
    @idEstudiante INT,
    @idCurso INT
AS
BEGIN
    DECLARE @anio INT;
    DECLARE @idMateria INT;
    DECLARE @hoy DATE;

    SET @hoy = GETDATE();

    -- saco anio e idMateria del curso objetivo
    SELECT @anio = anio, @idMateria = idMateria
    FROM universidad.Cursos
    WHERE idCurso = @idCurso;

    -- chequeo simple: mismo curso o misma materia en el mismo a�o
    IF EXISTS (
        SELECT 1
        FROM universidad.Inscripciones i
        JOIN universidad.Cursos c ON c.idCurso = i.idCurso
        WHERE i.idEstudiante = @idEstudiante
          AND (i.idCurso = @idCurso OR c.idMateria = @idMateria)
          AND c.anio = @anio
    )
    BEGIN
        PRINT 'El alumno ya est� inscripto en este curso o en otro de la misma materia en ese a�o.';
    END
    ELSE
    BEGIN
        INSERT INTO universidad.Inscripciones
            (idEstudiante, idCurso, fechaInscripcion, notaTeorica, notaPractica, notaFinal, notaTeorica_2, notaTeoricaRecuperatorio)
        VALUES
            (@idEstudiante, @idCurso, @hoy, NULL, NULL, NULL, NULL, NULL);

        PRINT 'Inscripci�n realizada.';
    END
END
GO

-- Procedimiento 6 (Cargar nota)
CREATE PROCEDURE sp_CargarNota
    @idEstudiante INT,
    @idCurso INT,
    @tipoExamen VARCHAR(20), -- teorica1, teorica2, practica, recuperatorio
    @nota INT
AS
BEGIN
    DECLARE @t1 INT;
    DECLARE @t2 INT;
    DECLARE @p  INT;

    -- levanto notas que ya existen (si existe fila)
    SELECT
        @t1 = notaTeorica,
        @t2 = notaTeorica_2,
        @p  = notaPractica
    FROM universidad.Inscripciones
    WHERE idEstudiante = @idEstudiante
      AND idCurso = @idCurso;

    IF @tipoExamen = 'recuperatorio'
    BEGIN
        -- condicion minima y muy literal del enunciado
        IF (@t1 < 4) OR (@t2 < 4) OR (@p < 4)
        BEGIN
            UPDATE universidad.Inscripciones
            SET notaTeoricaRecuperatorio = @nota
            WHERE idEstudiante = @idEstudiante
              AND idCurso = @idCurso;

            PRINT 'Recuperatorio cargado.';
        END
        ELSE
        BEGIN
            PRINT 'No se puede cargar recuperatorio (no hay instancias previas < 4).';
        END
    END
    ELSE IF @tipoExamen = 'teorica1'
    BEGIN
        UPDATE universidad.Inscripciones
        SET notaTeorica = @nota
        WHERE idEstudiante = @idEstudiante
          AND idCurso = @idCurso;

        PRINT 'Nota te�rica 1 cargada.';
    END
    ELSE IF @tipoExamen = 'teorica2'
    BEGIN
        UPDATE universidad.Inscripciones
        SET notaTeorica_2 = @nota
        WHERE idEstudiante = @idEstudiante
          AND idCurso = @idCurso;

        PRINT 'Nota te�rica 2 cargada.';
    END
    ELSE IF @tipoExamen = 'practica'
    BEGIN
        UPDATE universidad.Inscripciones
        SET notaPractica = @nota
        WHERE idEstudiante = @idEstudiante
          AND idCurso = @idCurso;

        PRINT 'Nota pr�ctica cargada.';
    END
    ELSE
    BEGIN
        PRINT 'Tipo de examen desconocido.';
    END
END
GO

-- 7 Crear un procedimiento que permita generar las cuotas de todos los alumnos cada mes del cuatrimestre actual, generando para ello la facturación y el cargo correspondiente a la cuenta corriente.
create or alter procedure universidad.generarCuotas

as
begin
	declare @hoy date = cast(getdate() as date);
	declare @idCurso int;
	declare @cuatriActual int;
	declare @idEstudiante int;
	declare @monto int;
	declare @fechaInicioCuatri date;
	declare @fechaFinCuatri date;
	declare @idMateria int;
	declare @fechaInscripcion date;
	
	declare @nuevoIdCuota int;
	declare @nuevoIdFactura int;
	declare @nuevoIdMovimiento int;

	select @nuevoIdCuota = ISNULL(MAX(idCuota), 0) + 1 from universidad.Cuota;
	select @nuevoIdFactura = ISNULL(MAX(idFactura), 0) + 1 from universidad.Factura;
	select @nuevoIdMovimiento = ISNULL(MAX(idMovimiento), 0) + 1 from universidad.CuentaCorriente;

	select @cuatriActual = idCuatrimestre from universidad.Cuatrimestre where getdate() between fechaInicio and fechaFin

	select @fechaInicioCuatri = fechainicio from universidad.Cuatrimestre where idCuatrimestre = @cuatriActual
	select @fechaFinCuatri = fechaFin from universidad.Cuatrimestre where idCuatrimestre = @cuatriActual

	select @idCurso = idCurso from universidad.Inscripciones where fechaInscripcion between @fechaInicioCuatri and @fechaFinCuatri
	select @idEstudiante = idEstudiante from universidad.Inscripciones where idCurso = @idCurso and fechaInscripcion between @fechaInicioCuatri and @fechaFinCuatri
	
	select @fechaInscripcion = fechaInscripcion from universidad.Inscripciones where idCurso = @idCurso and idEstudiante = @idEstudiante

	select @monto = sum(costoCursoMensual)
		from universidad.materias
		where idMateria = (select idMateria from universidad.Cursos where idCurso = @idCurso)


	insert into universidad.Cuota values (@nuevoIdCuota, @idEstudiante, @cuatriActual, @nuevoIdFactura, month(@fechaInscripcion), @monto, CAST(DATEADD(DAY, 30, @fechaInscripcion) AS DATE), 'PENDIENTE')
	insert into universidad.CuentaCorriente values (@nuevoIdMovimiento, @idEstudiante, getdate(), 'Cargo factura'+str(@nuevoIdFactura) + ' ' + str(month(@fechaInscripcion)) + '/' + str(year(@fechaInscripcion)), @monto, 'APLICADO')
	insert into universidad.Factura values (@nuevoIdFactura, @idEstudiante, month(@fechaInscripcion), year(@fechaInscripcion), @fechaInscripcion, CAST(DATEADD(DAY, 30, @fechaInscripcion) AS DATE), @monto, 'PENDIENTE')
end

-- Ejercicio 8
CREATE OR ALTER PROCEDURE GenerarCuotaAlumno
    @idEstudiante INT,
    @mes INT           
AS
BEGIN
    -- Variables
    DECLARE @anio INT;
    DECLARE @idFactura INT;
    DECLARE @idCuota INT;
    DECLARE @idMovimiento INT;
    DECLARE @montoCuota DECIMAL(10,2);

    -- Anio actual
    SET @anio = YEAR(GETDATE());

    -- Calcular ID para insertar en la factura, la cuota y el movimiento en cuenta corriente
    SELECT @idFactura = ISNULL(MAX(idFactura), 0) + 1 FROM universidad.Factura;
    SELECT @idCuota = ISNULL(MAX(idCuota), 0) + 1 FROM universidad.Cuota;
    SELECT @idMovimiento = ISNULL(MAX(idMovimiento), 0) + 1 FROM universidad.CuentaCorriente;

    -- Calcula el monto de la cuota (sumando costo de todas las materias del alumno)
    SELECT @montoCuota = SUM(m.costoCursoMensual)
    FROM universidad.Inscripciones i
    INNER JOIN universidad.Cursos c ON i.idCurso = c.idCurso
    INNER JOIN universidad.Materias m ON c.idMateria = m.idMateria
    WHERE i.idEstudiante = @idEstudiante;

    -- Inserto la factura
    INSERT INTO universidad.Factura (idFactura, idEstudiante, mes, anio, fechaEmision, fechaVencimiento, montoTotal, estadoPago)
    VALUES (@idFactura, @idEstudiante, @mes, @anio, GETDATE(), CAST(DATEADD(DAY, 30, GETDATE()) AS DATE), @montoCuota, 'Pendiente');

    -- Inserto la cuota
    INSERT INTO universidad.Cuota (idCuota, idEstudiante, idCuatrimestre, idFactura, mes, monto, fechaVencimiento, estadoPago)
    VALUES (@idCuota, @idEstudiante, 1, @idFactura, @mes, @montoCuota, CONVERT(DATE, DATEADD(DAY, 30, GETDATE())), 'Pendiente');

    -- InsertO el movimiento en cuenta corriente
    INSERT INTO universidad.CuentaCorriente (idMovimiento, idEstudiante, fecha, concepto, monto, estado)
    VALUES (@idMovimiento, @idEstudiante, GETDATE(), CONCAT('Cuota mes ', @mes, ' factura #', @idFactura), @montoCuota, 'Pendiente');
END;

-- Ejercicio 9
CREATE OR ALTER PROCEDURE CalcularInteresPorMora
AS 
BEGIN

	-- CALCULO EL �LTIMO ID DE MOVIMIENTO Y LE SUMO 1
	DECLARE @nuevoIdMovimiento INT;
	SELECT @nuevoIdMovimiento = ISNULL(MAX(idMovimiento), 0) + 1
    FROM universidad.CuentaCorriente;

	--INSERTO LOS DATOS EN TABLA CUENTA CORRIENTE
	INSERT INTO universidad.CuentaCorriente(idMovimiento,idEstudiante, fecha, concepto, monto, estado)
	SELECT @nuevoIdMovimiento,
		e.idEstudiante,
        CAST(GETDATE() AS DATE),
        'Inter�s por mora',
        SUM(c.monto) * (im.porcentajeInteres / 100),
        'Pendiente'


	FROM universidad.Cuota c
	INNER JOIN universidad.Estudiante e 
		ON c.idEstudiante = e.idEstudiante
	INNER JOIN universidad.InteresPorMora im 
		ON e.anioIngreso = im.anioCarrera


	WHERE fechaVencimiento < GETDATE() AND estadoPago = 'VENCIDA'
	GROUP BY e.idEstudiante
	HAVING COUNT(idCuota)>1;
END;

-- 10.Crear un procedimiento que permita registrar un pago a un alumno determinado.
create or alter procedure registarPago
	@idEstudiante int,
	@montoAPagar int,
	@concepto varchar(50),
	@facturaAPagar int

as
begin
	
	declare @hoy date = cast(getdate() as date);
	declare @nuevoIdMovimiento int;
	declare @montoActual int;
	
	select @nuevoIdMovimiento = isnull(max(idMovimiento), 0) + 1 from universidad.CuentaCorriente

	if exists (select 1 from universidad.Estudiante where idEstudiante = @idEstudiante) and
		exists (select 1 from universidad.Factura where idFactura = @facturaAPagar) and
		@montoAPagar = (select montoTotal from universidad.Factura where idFactura = @facturaAPagar)
		begin
			select top 1 @montoActual = cc.monto
			from universidad.CuentaCorriente as cc
			where cc.idEstudiante = @idEstudiante
			order by cc.idMovimiento desc

			declare @nuevoMonto int = isnull(@montoActual, 0) - @montoAPagar;

			insert into universidad.CuentaCorriente (idMovimiento, idEstudiante, fecha, concepto, monto, estado)
			values (@nuevoIdMovimiento, @idEstudiante, @hoy, @concepto, @nuevoMonto, 'ACREDITADO');
		end
	else
		begin
			raiserror ('Algunos de los datos ingresado (estudiante, factura o monto) no existen en la base de datos', 11, 1);
		end
end


-- FUNCIONES CON DEVOLUCIÓN ESCALAR 

-- 11. Crear una funci�n que permita conocer el saldo de la cuenta corriente de un alumno determinado.
CREATE OR ALTER FUNCTION universidad.SaldoDeCuentaDeUnAlumno
(
    @idEstudiante INT
)
RETURNS DECIMAL(10,2)
AS
BEGIN
    DECLARE @saldo DECIMAL(10,2);

    SELECT @saldo = ISNULL(SUM(monto), 0)
    FROM universidad.CuentaCorriente
    WHERE idEstudiante = @idEstudiante;

    RETURN @saldo;
END;

--12. Crear una funci�n de devuelva la cantidad de vacantes de un curso, tomando como par�metro que cada curso puede tener como m�ximo 35 alumnos.
CREATE OR ALTER FUNCTION universidad.CantidadVacantes
(
    @idCurso INT
)
RETURNS INT
AS
BEGIN
    DECLARE @inscriptos INT;
    DECLARE @vacantes INT;

   
    SELECT @inscriptos = COUNT(*)
    FROM universidad.Inscripciones
    WHERE idCurso = @idCurso;

    SET @vacantes = 35 - @inscriptos;

    IF @vacantes < 0
        SET @vacantes = 0;

    RETURN @vacantes;
END;

-- Funcion escalar 13 (Nombre completo)
CREATE FUNCTION universidad.fn_NombreCompleto
(
    @idEstudiante INT
)
RETURNS VARCHAR(120)
AS
BEGIN
    DECLARE @nom  VARCHAR(60);
    DECLARE @ape  VARCHAR(60);
    DECLARE @full VARCHAR(120);

    SELECT
        @nom = nombre,
        @ape = apellido
    FROM universidad.Estudiante
    WHERE idEstudiante = @idEstudiante;

    -- Esto tuve que armarlo a mano
    SET @full = @nom + ' ' + @ape;

    RETURN @full;   -- puede volver Null si no encontr�
END

-- Funcion escalar 14 (Calcular promedio)
CREATE FUNCTION universidad.fn_PromedioFinalCurso
(
    @idEstudiante INT,
    @idCurso      INT
)
RETURNS DECIMAL(5,2)
AS
BEGIN
    DECLARE @t1 INT;
    DECLARE @t2 INT;
    DECLARE @p  INT;
    DECLARE @r  INT;   -- recuperatorio
    DECLARE @n  INT;   -- cant de notas consideradas
    DECLARE @s  INT;   -- suma
    DECLARE @prom DECIMAL(5,2);

    SELECT
        @t1 = notaTeorica,
        @t2 = notaTeorica_2,
        @p  = notaPractica,
        @r  = notaTeoricaRecuperatorio
    FROM universidad.Inscripciones
    WHERE idEstudiante = @idEstudiante
      AND idCurso      = @idCurso;

    -- si hay recuperatorio usamos ese en lugar del teorico1
    IF @r IS NOT NULL AND @r > 0
        SET @t1 = @r;

    -- cont de notas validas
    SET @n = 0; SET @s = 0;

    IF @t1 IS NOT NULL BEGIN SET @n = @n + 1; SET @s = @s + @t1; END
    IF @t2 IS NOT NULL BEGIN SET @n = @n + 1; SET @s = @s + @t2; END
    IF @p  IS NOT NULL BEGIN SET @n = @n + 1; SET @s = @s + @p;  END
    IF @n = 0
        SET @prom = 0; -- sin datos devuelve 0
    ELSE
        SET @prom = CAST(@s AS DECIMAL(10,2)) / @n;

    RETURN @prom;
END

-- Ejercicio 15
CREATE OR ALTER FUNCTION f_DevolverEstado(@estudiante int,@cuota int)
RETURNS VARCHAR(20)
AS
BEGIN
	DECLARE @estadoPago VARCHAR(20);

	SELECT @estadoPago = c.estadoPago
	FROM universidad.Cuota c
	WHERE c.idEstudiante = @estudiante AND c.idCuota = @cuota;

	RETURN @estadoPago
	
END;

-- Ejercicio 16
CREATE OR ALTER FUNCTION f_especialidadProfesor (@nombre varchar(20))
RETURNS VARCHAR(20)
AS
BEGIN
	DECLARE @especialidad VARCHAR(50);

	SELECT @especialidad = p.especialidad
	FROM universidad.Profesor p
	WHERE p.nombre = @nombre;

	-- CASO EN QUE NO ENCUENTRE AL PROFESOR
	if @especialidad is NULL
		BEGIN
			SET @especialidad = 'No encontrada';
		END;
	return @especialidad;
END;

-- 17 Calcular el monto total adeudado por un estudiante pasándole el nombre como parámetro. Si existe más de un estudiante con ese nombre devolver -1.
create function totalAdeudado (@nombre varchar(20))
returns int
as 
begin
    select e.nombre, SUM(f.monto)
    from universidad.estudiante as e, universidad.factura as f
    where e.nombre = @nombre and
    estadoPago <> 'PAGADA'
end


-- FUNCIONES CON DEVOLUCIÓN TABLA
-- 18. Listar todos los cursos en los que estan inscripto un estudiante.
CREATE OR ALTER FUNCTION universidad.InscripcionesPorEstudiante
(
    @idEstudiante INT
)
RETURNS TABLE
AS
RETURN
(
    SELECT 
        c.idCurso,
        c.nombreCurso,
        c.descripcion,
        c.anio
    FROM universidad.Inscripciones i
    INNER JOIN universidad.Cursos c 
        ON i.idCurso = c.idCurso
    WHERE i.idEstudiante = @idEstudiante
);

CREATE OR ALTER FUNCTION universidad.ObternerCuotasImpagasPorEstudiante
(
    @idEstudiante INT
)
RETURNS TABLE
AS
RETURN
(
    SELECT 
       idFactura, idEstudiante, mes, anio, fechaEmision, fechaVencimiento, montoTotal, estadoPago
    FROM universidad.Factura 
    WHERE idEstudiante = @idEstudiante
          AND estadoPago NOT IN ('PAGADA', 'CANCELADA')
);

-- 19. Obtener todas las cuotas impagas de un estudiante
CREATE OR ALTER FUNCTION universidad.ObternerCuotasImpagasPorEstudiante
(
    @idEstudiante INT
)
RETURNS TABLE
AS
RETURN
(
    SELECT 
       idFactura, idEstudiante, mes, anio, fechaEmision, fechaVencimiento, montoTotal, estadoPago
    FROM universidad.Factura 
    WHERE idEstudiante = @idEstudiante
          AND estadoPago NOT IN ('PAGADA', 'CANCELADA')
);

-- Funcion table 20 (Listar prodes)
CREATE FUNCTION universidad.fn_ProfesoresPorCuatrimestre
(
    @idCuatrimestre INT
)
RETURNS TABLE
AS
RETURN
(
    SELECT DISTINCT 
        p.idProfesor,
        p.nombre,
        p.apellido,
        p.especialidad,
        c.nombreCurso
    FROM universidad.Profesor p
    INNER JOIN universidad.Cursos c ON p.idProfesor = c.idProfesor
    INNER JOIN universidad.Cuatrimestre cu ON c.anio BETWEEN YEAR(cu.fechaInicio) AND YEAR(cu.fechaFin)
    WHERE cu.idCuatrimestre = @idCuatrimestre
);

-- Funcion table 21 (+3 cursos activos)
CREATE FUNCTION universidad.fn_MateriasConMasDe3CursosActivos()
RETURNS TABLE
AS
RETURN
(
    SELECT 
        m.idMateria,
        m.nombreMateria,
        COUNT(c.idCurso) AS cantidadCursos
    FROM universidad.Materias m
    INNER JOIN universidad.Cursos c ON m.idMateria = c.idMateria
    GROUP BY m.idMateria, m.nombreMateria
    HAVING COUNT(c.idCurso) > 3
);

-- Funcion table 22 (Estudiantes activos)
CREATE FUNCTION universidad.fn_EstudiantesConMatriculaActiva
(
    @anio INT
)
RETURNS TABLE
AS
RETURN
(
    SELECT DISTINCT 
        e.idEstudiante,
        e.nombre,
        e.apellido,
        m.anio,
        m.estadoPago
    FROM universidad.Matriculacion m
    INNER JOIN universidad.Estudiante e 
        ON e.idEstudiante = m.idEstudiante
    WHERE m.anio = @anio
      AND m.estadoPago = 'PAGADA' -- activa=pagada
);

-- Ejercicio 23
CREATE OR ALTER FUNCTION f_ObtenerFacturaPorMes (@mes INT)
RETURNS TABLE
AS
RETURN (select * from universidad.Factura where MONTH(fechaEmision) = @mes);

SELECT * FROM dbo.f_ObtenerFacturaPorMes(10);

-- Ejercicio 24
CREATE OR ALTER FUNCTION f_ListarCursos (@cantidad int)
RETURNS TABLE
AS

RETURN(
	SELECT c.nombreCurso
	FROM universidad.Cursos c
	INNER JOIN universidad.Inscripciones i
		ON i.idCurso = c.idCurso
	GROUP BY (c.nombreCurso)
	HAVING COUNT(i.idEstudiante)>@cantidad
);

--25 Mostrar los movimientos de cuenta corriente de un estudiante.
create function movimientosCuentaCorriente(@idEstudiante int)
returns @resultado table (idEstudiante int, nombre varchar(50), monto int, estado varchar(50))
as
begin
    insert into @resultado
    select cc.idEstudiante, e.nombre, cc.monto, cc.concepto
        from universidad.CuentaCorriente as cc, universidad.Estudiante as e
        where cc.idEstudiante = e.idEstudiante and 
        cc.idEstudiante = @idEstudiante

    return
end 

-- 26 Listar los cursos dictados por un profesor en un año específico.
create function cursosDictados(@idProfesor int)
returns @resultado table (idProfesor int, nombre varchar(50), idCurso int, anio int)
as
begin
    insert into @resultado
    select c.idProfesor, p.nombre, c.idCurso, anio
        from universidad.profesor as p, universidad.cursos as c
        where c.idProfesor = p.idProfesor and
        c.idProfesor = @idProfesor
        
    return
end

-- Funcion table 27 (Nota +8)
CREATE FUNCTION universidad.fn_InscripcionesConNotaFinalMayorA
(
    @notaMin DECIMAL(4,2)
)
RETURNS TABLE
AS
RETURN
(
    SELECT 
        i.idEstudiante,
        i.idCurso,
        i.notaFinal,
        e.nombre,
        e.apellido,
        c.nombreCurso
    FROM universidad.Inscripciones i
    INNER JOIN universidad.Estudiante e ON i.idEstudiante = e.idEstudiante
    INNER JOIN universidad.Cursos c ON i.idCurso = c.idCurso
    WHERE i.notaFinal > @notaMin
);


-- CURSORES 

--28. Listar todos los estudiantes y sus notas finales por curso.
CREATE OR ALTER PROCEDURE universidad.ListarNotasFinalesPorCurso

AS
BEGIN
    DECLARE 
        @idCurso INT,
        @nombreCurso VARCHAR(100),
        @idEstudiante INT,
        @nombreEstudiante VARCHAR(50),
        @apellidoEstudiante VARCHAR(50),
        @notaFinal DECIMAL(4,2);

    DECLARE cursorNotas CURSOR FOR
    SELECT 
        c.idCurso,
        c.nombreCurso,
        e.idEstudiante,
        e.nombre,
        e.apellido,
        i.notaFinal
    FROM universidad.Inscripciones i
    INNER JOIN universidad.Cursos c ON i.idCurso = c.idCurso
    INNER JOIN universidad.Estudiante e ON i.idEstudiante = e.idEstudiante
    ORDER BY c.idCurso, e.apellido;

    OPEN cursorNotas;

    PRINT 'LISTADO DE ESTUDIANTES Y SUS NOTAS FINALES POR CURSO';
    PRINT '-----------------------------------------------------';

    FETCH NEXT FROM cursorNotas 
    INTO @idCurso, @nombreCurso, @idEstudiante, @nombreEstudiante, @apellidoEstudiante, @notaFinal;

    WHILE @@FETCH_STATUS = 0
    BEGIN
        PRINT CONCAT(
            'Curso: ', @nombreCurso,
            ' | Estudiante: ', @nombreEstudiante, ' ', @apellidoEstudiante,
            ' | Nota Final: ', @notaFinal
        );

        FETCH NEXT FROM cursorNotas 
        INTO @idCurso, @nombreCurso, @idEstudiante, @nombreEstudiante, @apellidoEstudiante, @notaFinal;
    END;

    CLOSE cursorNotas;
    DEALLOCATE cursorNotas;
END;

--29. Mostrar el historial de pagos de cada estudiante.
CREATE OR ALTER PROCEDURE universidad.MostrarHistorialPagos
AS
BEGIN
    DECLARE 
        @idEstudiante INT,
        @nombre VARCHAR(50),
        @apellido VARCHAR(50),
        @fecha DATE,
        @concepto VARCHAR(100),
        @monto DECIMAL(10,2),
        @estado VARCHAR(20);

    DECLARE cur_historial CURSOR FOR
    SELECT 
        e.idEstudiante,
        e.nombre,
        e.apellido,
        c.fecha,
        c.concepto,
        c.monto,
        c.estado
    FROM universidad.CuentaCorriente c
    INNER JOIN universidad.Estudiante e 
        ON e.idEstudiante = c.idEstudiante
    ORDER BY e.idEstudiante, c.fecha;

    OPEN cur_historial;

    FETCH NEXT FROM cur_historial INTO 
        @idEstudiante, @nombre, @apellido, @fecha, @concepto, @monto, @estado;

    PRINT 'HISTORIAL DE PAGOS DE ESTUDIANTES';
    PRINT '-----------------------------------';

    WHILE @@FETCH_STATUS = 0
    BEGIN
        PRINT CONCAT(
            'Estudiante: ', @nombre, ' ', @apellido,
            ' | Fecha: ', CONVERT(VARCHAR(10), @fecha, 103),
            ' | Concepto: ', @concepto,
            ' | Monto: ', @monto,
            ' | Estado: ', @estado
        );

        FETCH NEXT FROM cur_historial INTO 
            @idEstudiante, @nombre, @apellido, @fecha, @concepto, @monto, @estado;
    END;

    CLOSE cur_historial;
    DEALLOCATE cur_historial;
END;

-- Cursor 30 (Listar materias, profesores, cursos)
CREATE PROCEDURE universidad.sp_ListarMaterias_Profesores_Cursos
AS
BEGIN
    DECLARE @idMateria INT,
            @nombreMateria NVARCHAR(100);
    DECLARE curMaterias CURSOR FOR
        SELECT idMateria, nombreMateria
        FROM universidad.Materias;
    DECLARE @res TABLE
    (
        idMateria   INT,
        materia     NVARCHAR(100),
        idCurso     INT,
        nombreCurso NVARCHAR(200),
        anio        INT,
        idProfesor  INT,
        profesor    NVARCHAR(200)
    );

    OPEN curMaterias;
    FETCH NEXT FROM curMaterias INTO @idMateria, @nombreMateria;
    WHILE @@FETCH_STATUS = 0
    BEGIN
        -- Para cada materia traigo sus cursos y el profesor del curso
        INSERT INTO @res (idMateria, materia, idCurso, nombreCurso, anio, idProfesor, profesor)
        SELECT  c.idMateria,
                @nombreMateria,
                c.idCurso,
                c.nombreCurso,
                c.anio,
                p.idProfesor,
                p.nombre + ' ' + p.apellido
        FROM universidad.Cursos c
        INNER JOIN universidad.Profesor p ON p.idProfesor = c.idProfesor
        WHERE c.idMateria = @idMateria;

        FETCH NEXT FROM curMaterias INTO @idMateria, @nombreMateria;
    END

    CLOSE curMaterias;
    DEALLOCATE curMaterias;

    SELECT *
    FROM @res
    ORDER BY materia, nombreCurso, profesor;
END

-- Cursor 31 (Mostrar inscripciones)
CREATE PROCEDURE universidad.sp_ListarInscripciones_PorCuatrimestre_Curso
AS
BEGIN
    DECLARE @idCua INT,
            @nombreCua NVARCHAR(50),
            @ini DATE,
            @fin DATE;

    DECLARE curCua CURSOR FOR
        SELECT idCuatrimestre, nombre, fechaInicio, fechaFin
        FROM universidad.Cuatrimestre;

    DECLARE @res TABLE
    (
        idCuatrimestre   INT,
        cuatrimestre     NVARCHAR(50),
        idCurso          INT,
        nombreCurso      NVARCHAR(200),
        idEstudiante     INT,
        estudiante       NVARCHAR(200),
        fechaInscripcion DATE
    );

    OPEN curCua;
    FETCH NEXT FROM curCua INTO @idCua, @nombreCua, @ini, @fin;

    WHILE @@FETCH_STATUS = 0
    BEGIN
        /* Para cada cuatrimestre traigo las inscripciones dentro del rango de fechas */
        INSERT INTO @res (idCuatrimestre, cuatrimestre, idCurso, nombreCurso, idEstudiante, estudiante, fechaInscripcion)
        SELECT  @idCua,
                @nombreCua,
                c.idCurso,
                c.nombreCurso,
                i.idEstudiante,
                e.nombre + ' ' + e.apellido,
                i.fechaInscripcion
        FROM universidad.Inscripciones i
        INNER JOIN universidad.Cursos c      ON c.idCurso = i.idCurso
        INNER JOIN universidad.Estudiante e  ON e.idEstudiante = i.idEstudiante
        WHERE i.fechaInscripcion >= @ini
          AND i.fechaInscripcion <= @fin;

        FETCH NEXT FROM curCua INTO @idCua, @nombreCua, @ini, @fin;
    END

    CLOSE curCua;
    DEALLOCATE curCua;

    SELECT *
    FROM @res
    ORDER BY idCuatrimestre, nombreCurso, estudiante;
END

-- Ejercicio 32
CREATE OR ALTER FUNCTION f_ListarCursos (@cantidad int)
RETURNS TABLE
AS

RETURN(
	SELECT c.nombreCurso
	FROM universidad.Cursos c
	INNER JOIN universidad.Inscripciones i
		ON i.idCurso = c.idCurso
	GROUP BY (c.nombreCurso)
	HAVING COUNT(i.idEstudiante)>@cantidad
);

SELECT * FROM dbo.f_ListarCursos(30);

-- Ejercicio 33
CREATE OR ALTER PROCEDURE pCursorInscriptos
AS
BEGIN
	DECLARE @nombreCurso VARCHAR(150),
			@descripcion VARCHAR(150),
			@cantidad INT
	DECLARE cursorCantidadInscriptos CURSOR FOR
		SELECT c.nombreCurso,
			   c.descripcion,
			   COUNT(c.idCurso) as cantidadDeInscriptos
		FROM universidad.Cursos c
		INNER JOIN universidad.Inscripciones i ON c.idCurso = i.idCurso
		GROUP BY c.nombreCurso,c.descripcion;
	OPEN cursorCantidadInscriptos;
	FETCH NEXT FROM cursorCantidadInscriptos INTO @nombreCurso, @descripcion, @cantidad;
	WHILE @@FETCH_STATUS = 0
	BEGIN 
		PRINT CONCAT('El curso "', @nombreCurso,'" (', @descripcion,') tiene ', @cantidad, ' inscriptos.');
		FETCH NEXT FROM cursorCantidadInscriptos INTO @nombreCurso, @descripcion, @cantidad;
	END
	CLOSE cursorCantidadInscriptos;
	DEALLOCATE cursorCantidadInscriptos;
END;

-- Ejercicio 34
CREATE OR ALTER PROCEDURE pCursorInscriptos
AS
BEGIN
	DECLARE @nombreCurso VARCHAR(150),
			@descripcion VARCHAR(150),
			@cantidad INT
	DECLARE cursorCantidadInscriptos CURSOR FOR
		SELECT c.nombreCurso,
			   c.descripcion,
			   COUNT(c.idCurso) as cantidadDeInscriptos
		FROM universidad.Cursos c
		INNER JOIN universidad.Inscripciones i ON c.idCurso = i.idCurso
		GROUP BY c.nombreCurso,c.descripcion;
	OPEN cursorCantidadInscriptos;
	FETCH NEXT FROM cursorCantidadInscriptos INTO @nombreCurso, @descripcion, @cantidad;
	WHILE @@FETCH_STATUS = 0
	BEGIN 
		PRINT CONCAT('El curso "', @nombreCurso,'" (', @descripcion,') tiene ', @cantidad, ' inscriptos.');
		FETCH NEXT FROM cursorCantidadInscriptos INTO @nombreCurso, @descripcion, @cantidad;
	END
	CLOSE cursorCantidadInscriptos;
	DEALLOCATE cursorCantidadInscriptos;
END;

-- Ejercicio 35
CREATE OR ALTER PROCEDURE pCursorInteresMora
AS
BEGIN
	DECLARE @anio INT, 
			@porcentaje FLOAT
	DECLARE cursorInteresMora CURSOR FOR
		SELECT anioCarrera,
			   porcentajeInteres AS PorcentajeInteres
		FROM universidad.InteresPorMora;
	OPEN cursorInteresMora;
	FETCH NEXT FROM cursorInteresMora INTO @anio, @porcentaje;
	WHILE @@FETCH_STATUS = 0
	BEGIN
		SET @porcentaje = @porcentaje * 100
		PRINT CONCAT ('El porcentaje del a�o # ',@anio,' es de ', @porcentaje)
		FETCH NEXT FROM cursorInteresMora INTO @anio, @porcentaje;
	END
END;

CLOSE cursorInteresMora;
DEALLOCATE cursorInteresMora;

-- 36. Listar los cursos con mayor cantidad de inscripciones
declare
	@idCurso int,
	@cantIns int

declare cu_inscripciones cursor local static read_only for 
	select idCurso, count(*) as cantIns
	from universidad.Inscripciones
	group by idCurso
	order by count(*) desc

open cu_inscripciones;

fetch next from cu_inscripciones into @idCurso, @cantIns
while @@FETCH_STATUS = 0
	begin
		print 'Curso: ' + str(@idCurso) + ' Inscripciones: ' + str(@cantIns);
		fetch next from cu_inscripciones into @idCurso, @cantIns
	end

close cu_inscripciones
deallocate cu_inscripciones

-- 37. Mostrar los estudiantes que no tienen matrícula en el año actual.
declare @idEstudiante int, @nombre varchar(50)
declare @hoy date = cast(getdate() as date)
declare @anio INT = year(@hoy)

declare cu_alumnos cursor local static read_only for
	select distinct m.idEstudiante, e.nombre
	from universidad.Matriculacion as m, universidad.Estudiante as e
	where m.idEstudiante = e.idEstudiante and
	anio <> @anio

open cu_alumnos;

fetch next from cu_alumnos into @idEstudiante, @nombre
while @@FETCH_STATUS = 0
	begin
		print 'Alumnos sin matrícula: ' + str(@idEstudiante) + ', ' + @nombre
		fetch next from cu_alumnos into @idEstudiante, @nombre
	end

close cu_alumnos
deallocate cu_alumnos


-- SQL DINAMICO

--38. Listar estudiantes seg�n un campo de b�squeda variable (nombre, apellido, email, anio de ingreso), definido por el usuario.
CREATE OR ALTER PROCEDURE universidad.BuscarEstudiantePorCampo
(
    @campo NVARCHAR(50),
    @valor NVARCHAR(100)
)
AS
BEGIN
    DECLARE @sql NVARCHAR(MAX);

    IF @campo NOT IN ('nombre', 'apellido', 'email', 'anioIngreso')
    BEGIN
        PRINT 'Campo no v�lido.';
        RETURN;
    END;
    
    SET @sql = 'SELECT idEstudiante, nombre, apellido, email, anioIngreso FROM universidad.Estudiante WHERE ' + @campo + ' = @valor';

    EXEC sp_executesql @sql, N'@valor NVARCHAR(100)', @valor = @valor;
END;

--   39. Consultar inscripciones filtrando por una combinaci�n din�mica de notas (por ejemplo, nota_teorica_1, nota_pr�ctica, nota_final) y operador (menor, mayor, igual).
CREATE OR ALTER PROCEDURE universidad.FiltrarInscripcionesPorNota
(
    @campoNota NVARCHAR(50),   
    @operador NVARCHAR(5),     
    @valor DECIMAL(4,2)        
)
AS
BEGIN
    DECLARE @sql NVARCHAR(MAX);

    IF @campoNota NOT IN ('notaTeorica', 'notaPractica', 'notaFinal', 'notaTeorica_2', 'notaTeoricaRecuperatorio')
    BEGIN
        PRINT ' Campo no v�lido. INGRESE UNA DE ESTAS OPCIONES: notaTeorica, notaPractica, notaFinal, notaTeorica_2 o notaTeoricaRecuperatorio.';
        RETURN;
    END;
    
    IF @operador NOT IN ('>', '<', '=', '>=', '<=')
    BEGIN
        PRINT ' Operador no v�lido. INGRESE UNA DE ESTAS OPCIONES: >, <, =, >= o <=.';
        RETURN;
    END;

    SET @sql = 'SELECT idEstudiante, idCurso, ' + @campoNota + ' AS Nota
                FROM universidad.Inscripciones
                WHERE ' + @campoNota + ' ' + @operador + ' @valor';

    EXEC sp_executesql @sql, N'@valor DECIMAL(4,2)', @valor = @valor;
END;

--  40. Listar cursos que tengan m�s de X inscriptos, donde X es un par�metro, y el campo de agrupaci�n puede ser por a�o, materia o profesor.
CREATE OR ALTER PROCEDURE universidad.ListarCursosPorCantidadInscriptos
(
    @campoAgrupacion NVARCHAR(50),  
    @minimoInscriptos INT              
)
AS
BEGIN
    DECLARE @sql NVARCHAR(MAX);

    IF @campoAgrupacion NOT IN ('anio', 'idMateria', 'idProfesor')
    BEGIN
        PRINT ' INGRESE UNA OPCION VALIDA: anio, idMateria o idProfesor.';
        RETURN;
    END;

    SET @sql = '
        SELECT 
            c.' + @campoAgrupacion + ' AS Agrupacion,
            COUNT(i.idEstudiante) AS CantidadInscriptos
        FROM universidad.Cursos c
        INNER JOIN universidad.Inscripciones i ON i.idCurso = c.idCurso
        GROUP BY c.' + @campoAgrupacion + '
        HAVING COUNT(i.idEstudiante) > @minimoInscriptos
        ORDER BY CantidadInscriptos DESC;';

    EXEC sp_executesql @sql, N'@minimoInscriptos INT', @minimoInscriptos = @minimoInscriptos;
END;

-- SQL dinamico 41 (Reporte de facturas)
CREATE PROCEDURE Universidad.ReporteFacturas
    @CampoAgrupacion NVARCHAR(50)
AS
BEGIN
    DECLARE @Sql NVARCHAR(MAX);

    SET @Sql = '
        SELECT ' + @CampoAgrupacion + ', COUNT(*) AS CantidadFacturas, SUM(monto) AS TotalFacturado
        FROM Universidad.Matriculacion
        GROUP BY ' + @CampoAgrupacion + '
        ORDER BY ' + @CampoAgrupacion + ';';

    EXEC sp_executesql @Sql;
END;

-- SQL dinamico 42 (Cuotas vencidas)
CREATE PROCEDURE Universidad.ListarCuotasVencidas
    @CampoOrden NVARCHAR(50)
AS
BEGIN
    DECLARE @Sql NVARCHAR(MAX);

    SET @Sql = '
        SELECT idMatricula, idEstudiante, anio, fechaPago, monto, estadoPago
        FROM Universidad.Matriculacion
        WHERE estadoPago = PENDIENTE
        ORDER BY ' + @CampoOrden + ';';

    EXEC sp_executesql @Sql;
END;

-- Ejercicio 43
CREATE OR ALTER PROCEDURE pDinamico_Cursos
	@costoMensual INT,
	@cantCreditos INT,
	@anio INT
AS 
BEGIN 
	DECLARE @sql NVARCHAR(MAX);

	SET @sql = N'
		SELECT c.nombreCurso,
			   m.costoCursoMensual,
			   m.creditos
		FROM universidad.Cursos c
		INNER JOIN universidad.Materias m ON c.idMateria = m.idMateria
		LEFT JOIN universidad.Inscripciones i ON i.idCurso = c.idCurso
		WHERE 1=1';

	IF @costoMensual IS NOT NULL
		SET @sql += N' AND m.costoCursoMensual > ' + CAST(@costoMensual AS NVARCHAR(10));

	IF @cantCreditos IS NOT NULL
		SET @sql += N' AND m.creditos < ' + CAST(@cantCreditos AS VARCHAR(10));

	IF @anio IS NOT NULL
		SET @sql += N' AND YEAR(i.fechaInscripcion) = ' + CAST(@anio AS VARCHAR(10));
		
	PRINT @sql;

	EXEC sp_executesql @sql;
END;

EXEC pDinamico_Cursos @costoMensual = 25000, @cantCreditos = 12, @anio = 2025;

-- Ejercicio 44
CREATE OR ALTER PROCEDURE pDinamicoProfesores
    @cuatrimestre INT
AS
BEGIN
    DECLARE @sql NVARCHAR(MAX);
    DECLARE @fechaInicio DATE;
    DECLARE @fechaFin DATE;

    SELECT 
        @fechaInicio = fechaInicio,
        @fechaFin = fechaFin
    FROM universidad.Cuatrimestre
    WHERE idCuatrimestre = @cuatrimestre;

    SET @sql = N'
        SELECT DISTINCT p.nombre,
               p.apellido,
               p.especialidad
        FROM universidad.Inscripciones i
        INNER JOIN universidad.Cursos c ON c.idCurso = i.idCurso
        INNER JOIN universidad.Profesor p ON p.idProfesor = c.idProfesor
        WHERE i.fechaInscripcion BETWEEN @fechaInicio AND @fechaFin
        ORDER BY p.nombre;';

    EXEC sp_executesql 
        @sql, 
        N'@fechaInicio DATE, @fechaFin DATE',
        @fechaInicio = @fechaInicio,
        @fechaFin = @fechaFin;
END;

-- 45. Consultar movimientos de cuenta corriente filtrando por multiples conceptos seleccionados por el usuario (por ejemplo, 'matricula', 'cuota', 'factura'). */
CREATE OR ALTER PROCEDURE pDinamicoMovimientos
    @idEstudiante INT,
    @matricula BIT = 0,
    @cuota BIT = 0
AS 
BEGIN
    DECLARE @sql NVARCHAR(MAX);
    /* Si el usuario ingresa MATRICULA consultamos el MOVIMIENTO de la MATRICULAS del 
    estudiante que figuren PAGADO*/
    -- Matriculas que tiene cada estudiante registradas en CUENTA CORRIENTE
    IF @matricula = 1
        SET @sql = N' SELECT m.idMatricula,
           e.nombre,
           e.apellido,
           cc.fecha,
           cc.concepto,
           cc.monto,
           cc.estado
        FROM universidad.Estudiante e
        INNER JOIN universidad.Matriculacion m ON m.idEstudiante = e.idEstudiante
        INNER JOIN universidad.CuentaCorriente cc ON cc.idEstudiante = e.idEstudiante
        WHERE e.idEstudiante = @idEstudiante AND cc.estado = ''APLICADO'' ';

    /* Si el usuario ingresa CUOTA consultamos el MOVIMIENTO de la CUOTA del 
    estudiante */
    -- Cuotas que tiene un estudiante registradas en CUENTA CORRIENTE
    IF @cuota = 1
        SET @sql = N' SELECT c.idCuota,
            e.nombre,
            e.apellido,
            cc.fecha,
            cc.concepto,
            cc.monto,
            cc.estado
        FROM universidad.Estudiante e
        INNER JOIN universidad.Cuota c ON c.idEstudiante = e.idEstudiante
        INNER JOIN universidad.CuentaCorriente cc ON cc.idEstudiante = e.idEstudiante
        WHERE e.idEstudiante = @idEstudiante AND cc.estado = ''APLICADO'' ';

    IF @sql = N''
    BEGIN 
        PRINT 'SELECCIONE AL MENOS UNA OPCION (MATRICULA O CUOTA) ';
        RETURN;
    END

    EXEC sp_executesql
        @sql,
        N'@idEstudiante INT',
        @idEstudiante = @idEstudiante;
END;

-- 46. Listar inscripciones donde el usuario define qué columnas mostrar (por ejemplo, nota_final, nota_teorica_1, nota_practica)
CREATE OR ALTER PROCEDURE universidad.ListarInscripcionesColumnas
(
    @Columnas     NVARCHAR(MAX) = NULL,  -- ej: N'nota_final, nota_practica'
    @IdEstudiante INT = NULL,            -- opcional
    @Orden        NVARCHAR(200) = NULL   -- ej: N'nota_final DESC'
)
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @sql NVARCHAR(MAX) = N'';
    DECLARE @objId INT = OBJECT_ID(N'universidad.Inscripciones');
    IF @objId IS NULL
    BEGIN
        RAISERROR('No existe la tabla universidad.Inscripciones', 11, 1);
        RETURN;
    END

    -- Si no pasan columnas, no forzamos ninguna; pedimos que pasen algo
    IF @Columnas IS NULL OR LTRIM(RTRIM(@Columnas)) = N''
    BEGIN
        PRINT 'Pase columnas en @Columnas (coma-separadas). Columnas válidas:';
        SELECT name AS ColumnaValida
        FROM sys.columns
        WHERE object_id = @objId
        ORDER BY column_id;
        RETURN;
    END

    ;WITH req AS (
        SELECT LTRIM(RTRIM(value)) AS col
        FROM STRING_SPLIT(@Columnas, ',')
    ),
    valid AS (
        SELECT r.col,
               c.name AS real_name
        FROM req r
        JOIN sys.columns c
          ON c.object_id = @objId
         AND LOWER(c.name) = LOWER(r.col)
    )
    SELECT @sql = STRING_AGG('i.' + QUOTENAME(real_name), ', ')
    FROM valid;

    IF (@sql IS NULL OR @sql = N'')
    BEGIN
        PRINT 'Ninguna de las columnas solicitadas existe en universidad.Inscripciones. Columnas válidas:';
        SELECT name AS ColumnaValida
        FROM sys.columns
        WHERE object_id = @objId
        ORDER BY column_id;
        RETURN;
    END

    -- armar SELECT final
    SET @sql = N'SELECT ' + @sql + N'
                FROM universidad.Inscripciones AS i
                WHERE 1=1';

    IF @IdEstudiante IS NOT NULL
        SET @sql += N' AND i.idEstudiante = @pIdEstudiante';

    IF @Orden IS NOT NULL AND LTRIM(RTRIM(@Orden)) <> N''
        SET @sql += N' ORDER BY ' + @Orden;

    EXEC sp_executesql
        @sql,
        N'@pIdEstudiante INT',
        @pIdEstudiante = @IdEstudiante;
END

-- 47. Generar un listado de estudiantes con filtros dinámicos combinados (por ejemplo, año_ingreso > X AND apellido LIKE '%Y%')
CREATE OR ALTER PROCEDURE universidad.ListarEstudiantesFiltrado
(
    @Filtros NVARCHAR(MAX) = NULL,   -- ej: N'e.apellido LIKE ''%Y%'' AND e.anioIngreso > 2022'
    @Orden   NVARCHAR(200) = NULL,   -- ej: N'e.apellido ASC, e.nombre ASC'
    @Top     INT = NULL              -- opcional: limitar cantidad
)
AS
BEGIN
    DECLARE @sql NVARCHAR(MAX) = N'';

    SET @sql = N'SELECT ' 
        + CASE WHEN @Top IS NULL THEN N'' ELSE N'TOP(' + CAST(@Top AS NVARCHAR(10)) + N') ' END
        + N'* 
          FROM universidad.Estudiante AS e
          WHERE 1=1';

    IF @Filtros IS NOT NULL AND LTRIM(RTRIM(@Filtros)) <> N''
        SET @sql += N' AND ' + @Filtros;

    IF @Orden IS NOT NULL AND LTRIM(RTRIM(@Orden)) <> N''
        SET @sql += N' ORDER BY ' + @Orden;

    EXEC sp_executesql @sql;
END


-- TRIGGERS

--48. Trigger para actualizar el estado de pago de la cuota al registrar un pago.
CREATE OR ALTER TRIGGER universidad.trg_ActualizarEstadoPagoCuota

ON universidad.CuentaCorriente
AFTER INSERT
AS
BEGIN
  
    UPDATE c
    SET c.estadoPago = 'PAGADA'
    FROM universidad.Cuota c
    INNER JOIN inserted i 
        ON c.idEstudiante = i.idEstudiante
    WHERE i.monto > 0     
      AND c.estadoPago <> 'PAGADA';

      print'pago actualizado'
END;

--49. Trigger para calcular nota final al insertar una nota de recuperatorio.
CREATE OR ALTER TRIGGER universidad.trg_CalcularNotaFinal
ON universidad.Inscripciones
AFTER UPDATE
AS
BEGIN

    UPDATE i
    SET i.notaFinal = 
        (
            CASE 
                WHEN inserted.notaTeoricaRecuperatorio IS NOT NULL 
                     AND inserted.notaTeoricaRecuperatorio > inserted.notaTeorica
                    THEN (inserted.notaTeoricaRecuperatorio + inserted.notaPractica) / 2
                ELSE (inserted.notaTeorica + inserted.notaPractica) / 2
            END
        )
    FROM universidad.Inscripciones i
    INNER JOIN inserted 
        ON i.idEstudiante = inserted.idEstudiante
       AND i.idCurso = inserted.idCurso;
END;


-- Martin, ejecuta primero este Alter table para crear una nueva columna en la tabla universidad.Estudiante
-- (Pasa que para hacer el trigger 50, si o si tuve que anadir una columna llamada estado en la tabla universidad.Estudiante)
ALTER TABLE universidad.Estudiante
ADD estado VARCHAR(20) DEFAULT 'Activo';
GO

-- Luego ejecuta por separado este update para que pase de Null a activo
UPDATE universidad.Estudiante
SET estado = 'Activo'
WHERE estado IS NULL;
GO


-- Trigger 50 (Actualizacion de estado)
CREATE TRIGGER universidad.ActualizarEstadoBaja
ON universidad.Inscripciones
FOR DELETE
AS
BEGIN
    -- Actualiza el estado del estudiante eliminado a Baja
    UPDATE universidad.Estudiante
    SET estado = 'Baja'
    WHERE idEstudiante IN (SELECT DISTINCT idEstudiante FROM deleted);
END;

-- Trigger 51 (Generar movimiento cuenta corriente)
CREATE TRIGGER universidad.GenerarMovimientoPorFactura
ON universidad.Factura
FOR INSERT
AS
BEGIN
    -- Insertar movimiento por cada fila nueca en Factura
    INSERT INTO universidad.CuentaCorriente
        (idEstudiante, fecha, concepto, monto, estado)
    SELECT 
        i.idEstudiante,
        i.fechaEmision,
        'Cargo factura #' + CAST(i.idFactura AS VARCHAR(10)) + ' ' 
            + CAST(i.mes AS VARCHAR(2)) + '/' + CAST(i.anio AS VARCHAR(4)),
        -i.montoTotal, -- cargo= numero negativo
        'APLICADO'
    FROM inserted AS i;
END;

-- Ejercicio 52
CREATE OR ALTER TRIGGER tValidacionMateria
ON universidad.Inscripciones
INSTEAD OF INSERT /* El instead of se ejecuta en vez de hacer el INSERT para ALERTAR */
AS
BEGIN
	IF EXISTS (
		SELECT 1 
		FROM inserted i, 
             universidad.Cursos c_nuevo, 
             universidad.Cursos c_existente,
             universidad.Materias m_nueva,
             universidad.Materias m_existente,
             universidad.Inscripciones ins,
             universidad.Cuatrimestre cuatri
        WHERE 
              i.idCurso = c_nuevo.idCurso
              AND c_nuevo.idMateria = m_nueva.idMateria
              
              AND ins.idEstudiante = i.idEstudiante
              AND ins.idCurso = c_existente.idCurso
              AND c_existente.idMateria = m_existente.idMateria
              
              AND i.fechaInscripcion BETWEEN cuatri.fechaInicio AND cuatri.fechaFin
              AND ins.fechaInscripcion BETWEEN cuatri.fechaInicio AND cuatri.fechaFin
              
              AND m_nueva.idMateria = m_existente.idMateria
		)
	BEGIN
		PRINT 'EL ESTUDIANTE YA EST� INSCRIPTO A LA MATERIA EN OTRO CURSO DIFERENTE'
		ROLLBACK TRANSACTION /* PARA CANCELAR LA OPERACI�N Y QUE NO SE INSERTE EL DATO */
	END
	ELSE
		BEGIN
			INSERT INTO universidad.Inscripciones(idEstudiante,idCurso,fechaInscripcion,notaTeorica, notaPractica, notaFinal, notaTeorica_2, notaTeoricaRecuperatorio)
			SELECT idEstudiante,idCurso,fechaInscripcion, notaTeorica,notaPractica, notaFinal,notaTeorica_2, notaTeoricaRecuperatorio
			FROM inserted
			PRINT 'SE HA REGISTRADO CON EXITO LA INSCRIPCION'
		END
END;

-- Ejercicio 53
CREATE OR ALTER TRIGGER tActualizarEstado
ON universidad.Cuota
AFTER UPDATE
AS
BEGIN
	/* Esquema para ejercicio
	1. Se registra el pago de una factura
	2. Capturar el idFactura en Cuota para buscarlo en la tabla Factura 
	y despu�s cambiar el estado de pago
	*/
	UPDATE Factura 
	SET estadoPago = 
		CASE 
		WHEN NOT EXISTS (
			SELECT 1
			FROM universidad.Cuota c
			WHERE c.idFactura = f.idFactura
				AND c.estadoPago <> 'Pagado'
		)
		THEN 'Pagado'
		ELSE 'Pendiente'
		END
	FROM universidad.Factura f
	INNER JOIN inserted i ON f.idFactura = i.idFactura
END;

-- Ejercicio 54
CREATE OR ALTER TRIGGER tRegistrarCuota
ON universidad.Cuota
AFTER INSERT
AS
BEGIN
	/* 
	Esquema ejercicio
	1. Identificar el cuatrimestre actual
	2. Detectar un mes nuevo
	3. Insertar la cuota (insertar la nueva cuota para un estudiante en la tabla CUOTA)
	4. Insertar la factura asociada en la tabla FACTURA al inicio de mes 
	*/
	DECLARE @mes INT = MONTH(CAST(GETDATE() AS DATE))
	DECLARE @anio INT = YEAR(CAST(GETDATE() AS DATE))

	-- Como los ID no son autonum�ricos buscamos el �ltimo ID de cada tabla y le sumamos 1

	DECLARE @idCuota INT
	SELECT @idCuota = ISNULL(MAX(idCuota), 0) + 1 FROM universidad.Cuota;

	DECLARE @idFactura INT
	SELECT @idFactura = ISNULL(MAX(idFactura),0) + 1 FROM universidad.Factura;

	DECLARE @idMovimiento INT
	SELECT idMovimiento = ISNULL(MAX(idMovimiento),0) + 1 FROM universidad.CuentaCorriente

	DECLARE @idCuatrimestre INT;
	SELECT TOP 1 @idCuatrimestre = idCuatrimestre
	FROM universidad.Cuatrimestre 
	WHERE CAST(GETDATE() AS DATE) BETWEEN fechaInicio AND fechaFin;

	IF @idCuatrimestre IS NULL
	BEGIN 
		PRINT 'EL ESTUDIANTE NO SE INSCRIBIO ESTE CUATRIMESTRE'
	END

	-- INSERTAMOS LA FACTURA
	SELECT * FROM universidad.Factura
	INSERT INTO universidad.Factura (idFactura, idEstudiante, mes, anio, fechaEmision, fechaVencimiento, montoTotal, estadoPago)
	SELECT @idFactura,
		   i.idEstudiante,
		   @mes,
		   @anio,
		   CAST(GETDATE() AS DATE),
		   DATEADD(DAY, 10, GETDATE()),
		   SUM(m.costoCursoMensual),
		   'PENDIENTE'
	FROM universidad.Inscripciones i
	INNER JOIN universidad.Cursos c ON i.idCurso = c.idCurso
	INNER JOIN universidad.Materias m ON m.idMateria = c.idMateria
	WHERE c.anio = @anio
	GROUP BY i.idEstudiante;

	-- INSERTAMOS LA CUOTA

	INSERT INTO universidad.Cuota(idCuota,idEstudiante,idCuatrimestre,idFactura, mes, monto, fechaVencimiento,estadoPago)
	SELECT @idCuota,
		   i.idEstudiante,
		   @idCuatrimestre,
		   f.idFactura,
		   @mes,
		   SUM(m.costoCursoMensual),
		   DATEADD(DAY, 30, GETDATE()),
		   'PENDIENTE'
	FROM universidad.Inscripciones i
	INNER JOIN universidad.Cursos c ON i.idCurso = c.idCurso
	INNER JOIN universidad.Materias m ON c.idMateria = m.idMateria
	INNER JOIN universidad.Factura f ON f.idEstudiante = i.idEstudiante 
	
	AND f.mes = @mes AND f.anio = @anio
	WHERE c.anio = @anio
	GROUP BY i.idEstudiante;


	INSERT INTO universidad.CuentaCorriente(idMovimiento,idEstudiante, fecha, concepto, monto, estado)
	SELECT @idMovimiento,
		   i.idEstudiante,
		   CAST(GETDATE() AS DATE),
		   CONCAT('Cargo factura #',@idFactura,' ',@mes,'/',@anio),
		   SUM(m.costoCursoMensual),
		   'APLICADO'
	FROM universidad.Inscripciones i
	INNER JOIN universidad.Cursos c ON i.idCurso = c.idCurso
	INNER JOIN universidad.Materias m ON c.idMateria = m.idMateria
	WHERE c.anio = @anio
	GROUP BY i.idEstudiante;

	PRINT 'SE ACTUALIZARON LAS TABLAS CUOTA, FACTURA Y CUENTA CORRIENTE CORRECTAMENTE'
END;

-- 55. Trigger para impedir la inscripción si el estudiante está dado de baja.
create or alter trigger tr_control_inscripcion
on universidad.Inscripciones
after insert
as
begin
	if exists (
		select 1
		from inserted as i
		where not exists (
			select 1
			from universidad.Matriculacion as m
			where m.idEstudiante = i.idEstudiante and
				m.anio = year(getdate())
		)
	)
	begin
		print 'Lo sentimos no puedes inscribir a este alumno, no tiene matrícula vigente.'
	end
end

--56. Trigger para actualizar el monto total de la factura al insertar un ítem de factura.
create or alter trigger universidad.tr_agregar_item_factura
on universidad.itemfactura
after insert
as
begin
	
	declare @precioMateria int;
	declare @idCurso int;
	declare @idFactura int;
	declare @idMateria int;

	if exists (
		select *
		from inserted as i
		where exists(
			select 1
			from universidad.Factura as f
			where i.idFactura = f.idFactura
		)
	)
	
	begin

		select @idCurso = idCurso from inserted
		select @idFactura = idFactura from inserted
		select @idMateria = idMateria from universidad.Cursos where idCurso = @idCurso
		select @precioMateria = costoCursoMensual from ersidad.Materias where idMateria = @idMateria

		update universidad.factura set montoTotal = montoTotal + @precioMateria where idFactura = @idFactura 
	end
end

-- 57. Trigger para registrar interés por mora al detectar cuota vencida.
create or alter trigger universidad.tr_aplicar_interes
on universidad.Cuota
for insert
as
begin
	if exists (
		select *
		from inserted
		where estadoPago = 'VENCIDA'
	)
		
	begin
		declare @interes decimal (5, 2);
		declare @anioCarrera int;
		declare @anioIngreso int;
		declare @hoy date = cast(getdate() as date);
		declare @idEstudiante int;
		declare @idCuota  int;

		select @idEstudiante = idEstudiante,
		@idCuota = idCuota
		from inserted as i
		where i.estadoPago = 'VENCIDA'

		select @anioIngreso = year(anioIngreso) from universidad.Estudiante where idEstudiante = @idEstudiante 
		set @anioCarrera = year(@hoy) - @anioIngreso
		select @interes = porcentajeInteres from universidad.InteresPorMora where anioCarrera = @anioCarrera

		print 'Se detectó una cuota vencida, si le aplicará intereses'
		update universidad.Cuota set monto = monto + (monto * @interes) where idCuota = @idCuota
	end
end


-- TRANSACCIONES

--58. Registrar matr�cula de un estudiante y generar factura y movimiento en cuenta corriente.
CREATE OR ALTER PROCEDURE universidad.RegistrarMatriculaFacturaMovimiento
    @idEstudiante INT,
    @anio INT,
    @monto DECIMAL(10,2)
AS
BEGIN
    BEGIN TRY
        BEGIN TRANSACTION;

			DECLARE @idMatricula INT = (SELECT ISNULL(MAX(idMatricula), 0) + 1 FROM universidad.Matriculacion);
			INSERT INTO universidad.Matriculacion (idMatricula, idEstudiante, anio, fechaPago, monto, estadoPago)
			VALUES (@idMatricula, @idEstudiante, @anio, GETDATE(), @monto, 'PENDIENTE');

			DECLARE @idFactura INT = (SELECT ISNULL(MAX(idFactura), 0) + 1 FROM universidad.Factura);
			INSERT INTO universidad.Factura (idFactura, idEstudiante, mes, anio, fechaEmision, fechaVencimiento, montoTotal, estadoPago)
			VALUES (@idFactura, @idEstudiante, MONTH(GETDATE()), @anio, GETDATE(), DATEADD(DAY, 15, GETDATE()), @monto, 'PENDIENTE');

			DECLARE @idMovimiento INT = (SELECT ISNULL(MAX(idMovimiento), 0) + 1 FROM universidad.CuentaCorriente);
			INSERT INTO universidad.CuentaCorriente (idMovimiento, idEstudiante, fecha, concepto, monto, estado)
			VALUES (@idMovimiento, @idEstudiante, GETDATE(), CONCAT('Cargo matr�cula a�o ', @anio), -@monto, 'APLICADO');

        COMMIT TRANSACTION;
        PRINT ' Matr�cula, factura y movimiento registrados correctamente.';
    END TRY

    BEGIN CATCH
        ROLLBACK TRANSACTION;
        PRINT ' Error en el registro. Cambios revertidos.';
    END CATCH;
END;

--59. Inscribir a un estudiante en un curso y validar disponibilidad de vacantes.
CREATE OR ALTER PROCEDURE universidad.InscribirEstudianteEnCurso
    @idEstudiante INT,
    @idCurso INT
AS
BEGIN
    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @inscriptosActuales INT;
        DECLARE @vacantesMax INT = 35;

        SELECT @inscriptosActuales = COUNT(*)
        FROM universidad.Inscripciones
        WHERE idCurso = @idCurso;

        IF @inscriptosActuales >= @vacantesMax
        BEGIN
            PRINT ' No hay vacantes disponibles para este curso';
            ROLLBACK TRANSACTION;
            RETURN;
        END
        
        INSERT INTO universidad.Inscripciones (
            idEstudiante,
            idCurso,
            fechaInscripcion,
            notaTeorica,
            notaPractica,
            notaFinal,
            notaTeorica_2,
            notaTeoricaRecuperatorio
        )
        VALUES (
            @idEstudiante,
            @idCurso,
            GETDATE(),
            NULL, NULL, NULL, NULL, NULL
        );

        COMMIT TRANSACTION;
        PRINT ' Estudiante inscripto correctamente en el curso.';
    END TRY

    BEGIN CATCH
        ROLLBACK TRANSACTION;
        PRINT ' Error al inscribir al estudiante. Se revirtieron los cambios.';
    END CATCH
END;

--60. Registrar pago de cuota y actualizar estado de factura y cuenta corriente.
CREATE OR ALTER PROCEDURE universidad.RegistrarPagoCuota
    @idCuota INT,
    @fechaPago DATE = NULL
AS
BEGIN
    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @idEstudiante INT;
        DECLARE @idFactura INT;
        DECLARE @monto DECIMAL(10,2);
        DECLARE @fecha DATE = ISNULL(@fechaPago, GETDATE());

        SELECT 
            @idEstudiante = idEstudiante,
            @idFactura = idFactura,
            @monto = monto
        FROM universidad.Cuota
        WHERE idCuota = @idCuota;

        IF @idEstudiante IS NULL
        BEGIN
            PRINT 'No existe la cuota indicada.';
            ROLLBACK TRANSACTION;
            RETURN;
        END;

        UPDATE universidad.Cuota
        SET estadoPago = 'PAGADA'
        WHERE idCuota = @idCuota;

        UPDATE universidad.Factura
        SET estadoPago = 'PAGADA'
        WHERE idFactura = @idFactura;

        INSERT INTO universidad.CuentaCorriente (idMovimiento, idEstudiante, fecha, concepto, monto, estado)
        VALUES (
            (SELECT ISNULL(MAX(idMovimiento),0) + 1 FROM universidad.CuentaCorriente),
            @idEstudiante,
            @fecha,
            CONCAT('Pago cuota ID ', @idCuota, ' - Factura ', @idFactura),
            @monto,
            'APLICADO'
        );

        COMMIT TRANSACTION;
        PRINT ' Pago registrado correctamente. Factura y cuenta corriente actualizadas.';
    END TRY

    BEGIN CATCH
        ROLLBACK TRANSACTION;
        PRINT ' Error al registrar el pago. Se revirtieron los cambios.';
    END CATCH
END;
-- Transaccion 61 (Generar cuotas y registrar facturas)
CREATE PROCEDURE universidad.GenerarCuotasMensuales
    @Mes  INT,
    @Anio INT,
    @IdCuatrimestre INT = NULL, -- Si no se pone se intenta deducir
    @FechaVenc DATE = NULL -- Si no se pone, se fija dia 15
AS
BEGIN
    SET NOCOUNT ON;

    -- Fecha de vencimiento por defecto = d�a 15 del mes/anio pedido
    IF @FechaVenc IS NULL
        SET @FechaVenc = DATEFROMPARTS(@Anio, @Mes, 15);

    -- Si no se pone, se deduce por rango de fechas
    IF @IdCuatrimestre IS NULL
    BEGIN
        SELECT TOP (1) @IdCuatrimestre = c.idCuatrimestre
        FROM universidad.Cuatrimestre c
        WHERE DATEFROMPARTS(@Anio, @Mes, 1) BETWEEN c.fechaInicio AND c.fechaFin
        ORDER BY c.idCuatrimestre;
    END

    -- Montos calculados por alumno (a�o @Anio)
    IF @IdCuatrimestre IS NULL
        SET @IdCuatrimestre = 1;
    -- Suma de costoCursoMensual de las materias de los cursos donde est� inscripto
    -- Uso una subconsulta con GROUP BY (Me da paja buscar otra forma)

    -- 1. Facturas (solo a los que tienen monto menor a 0 y no tienen factura ese mes/anio)
    INSERT INTO universidad.Factura
        (idEstudiante, mes, anio, fechaEmision, fechaVencimiento, montoTotal, estadoPago)
    SELECT
        m.idEstudiante,
        @Mes,
        @Anio,
        CAST(GETDATE() AS DATE) AS fechaEmision,
        @FechaVenc AS fechaVencimiento,
        m.montoCalculado AS montoTotal,
        'PENDIENTE' AS estadoPago
    FROM (
        SELECT i.idEstudiante,
               SUM(mat.costoCursoMensual) AS montoCalculado
        FROM universidad.Inscripciones i
        INNER JOIN universidad.Cursos c  ON c.idCurso = i.idCurso
        INNER JOIN universidad.Materias mat ON mat.idMateria = c.idMateria
        WHERE c.anio = @Anio
        GROUP BY i.idEstudiante
    ) AS m
    WHERE m.montoCalculado > 0
      AND NOT EXISTS (
            SELECT 1
            FROM universidad.Factura f
            WHERE f.idEstudiante = m.idEstudiante
              AND f.mes = @Mes
              AND f.anio = @Anio
      );

    -- 2. Cuotas (para cada factura de ese mes/anio que a�n no tenga cuota)
    INSERT INTO universidad.Cuota
        (idEstudiante, idCuatrimestre, idFactura, mes, monto, fechaVencimiento, estadoPago)
    SELECT
        f.idEstudiante,
        @IdCuatrimestre,
        f.idFactura,
        f.mes,
        f.montoTotal,
        @FechaVenc,
        'PENDIENTE'
    FROM universidad.Factura f
    LEFT JOIN universidad.Cuota c
           ON c.idFactura = f.idFactura
    WHERE f.mes = @Mes
      AND f.anio = @Anio
      AND c.idCuota IS NULL;

    -- 3. Movimientos de cuenta corriente (cargo por cada factura sin movimiento)
    INSERT INTO universidad.CuentaCorriente
        (idEstudiante, fecha, concepto, monto, estado)
    SELECT
        f.idEstudiante,
        f.fechaEmision,
        'Cargo factura #' + CAST(f.idFactura AS VARCHAR(10)) + ' '
            + CAST(f.mes AS VARCHAR(2)) + '/' + CAST(f.anio AS VARCHAR(4)) AS concepto,
        -f.montoTotal,
        'APLICADO'
    FROM universidad.Factura f
    LEFT JOIN universidad.CuentaCorriente cc
           ON cc.idEstudiante = f.idEstudiante
          AND cc.concepto = 'Cargo factura #' + CAST(f.idFactura AS VARCHAR(10)) + ' '
                            + CAST(f.mes AS VARCHAR(2)) + '/' + CAST(f.anio AS VARCHAR(4))
    WHERE f.mes = @Mes
      AND f.anio = @Anio
      AND cc.idMovimiento IS NULL;
END

-- Transaccion 62 (dar de baja un estudiante)
CREATE PROCEDURE Universidad.DarDeBajaSiSaldoCero
    @idEstudiante INT
AS
BEGIN
    DECLARE @saldo INT;

    SELECT @saldo = ISNULL(SUM(monto), 0)
    FROM Universidad.CuentaCorriente
    WHERE idEstudiante = @idEstudiante;

    IF (@saldo = 0)
    BEGIN
        UPDATE Universidad.Estudiante
        SET estado = 'Baja'
        WHERE idEstudiante = @idEstudiante;
    END
END

-- Ejercicio 63
CREATE OR ALTER PROCEDURE pRegistrarNota
	@idEstudiante INT,
	@idCurso INT, 
	@tipoExamen VARCHAR(15),
	@nota INT
AS 
BEGIN
	DECLARE 
        @notaTeorica1 INT,
		@notaTeorica2 INT,
        @notaPractica INT,
        @notaFinal INT,
        @notaRecuperatorio INT;

	-- Modifico la nota seg�n el tipo de examen
	UPDATE universidad.Inscripciones
	SET
		notaTeorica = CASE WHEN @tipoExamen = 'TEORICO 1' THEN @nota ELSE notaTeorica END,
		notaTeorica_2 = CASE WHEN @tipoExamen = 'TEORICO 2' THEN @nota ELSE notaTeorica_2 END,
		notaPractica = CASE WHEN @tipoExamen = ' PRACTICO' THEN @nota ELSE notaPractica END,
		notaTeoricaRecuperatorio = CASE WHEN @tipoExamen = 'RECUPERATORIO' THEN @nota ELSE notaTeoricaRecuperatorio END
	WHERE idEstudiante = @idEstudiante AND idCurso = @idCurso
	
	-- Modifico las variables con las notas actuales
    SELECT 
        @notaTeorica1 = notaTeorica,
		@notaTeorica2 = notaTeorica_2,
        @notaPractica = notaPractica,
        @notaFinal = notaFinal,
        @notaRecuperatorio = notaTeoricaRecuperatorio
    FROM universidad.Inscripciones
    WHERE idEstudiante = @idEstudiante AND idCurso = @idCurso;

	-- Calculo la nota final con la nota actualizada
	IF ((@notaTeorica1 >= 4 AND @notaTeorica2 >= 4) OR @notaRecuperatorio>= 4) AND
		@notaPractica >= 4 AND @notaFinal >= 4
	BEGIN 
		UPDATE universidad.Inscripciones
		SET notaFinal = (@notaTeorica1 + @notaTeorica2 + @notaPractica) / 3
		WHERE idEstudiante = @idEstudiante AND idCurso = @idCurso;
	END
	
	ELSE

	BEGIN
		UPDATE universidad.Inscripciones
		SET notaFinal = 0 
		WHERE idEstudiante = @idEstudiante AND idCurso = @idCurso;
	END

END;

-- Ejercicio 64
CREATE OR ALTER PROCEDURE pInteresMoraCuotas
AS
BEGIN
	
	-- Uso cursor para modificar linea de CUOTAS vencidas
	DECLARE @idEstudiante INT,
			@nombre VARCHAR(150),
			@apellido VARCHAR(150),
			@idMovimiento INT

	SELECT @idMovimiento = ISNULL(MAX(idMovimiento),0) + 1 FROM universidad.CuentaCorriente;

	DECLARE cursorEstudiantesCuotas CURSOR FOR
		SELECT e.idEstudiante,
		   e.nombre,
		   e.apellido
		FROM universidad.Estudiante e
		INNER JOIN universidad.Cuota c ON c.idEstudiante = e.idEstudiante
		WHERE c.estadoPago = 'vencida';

	OPEN cursorEstudiantesCuotas;

	FETCH NEXT FROM cursorEstudiantesCuotas INTO @idEstudiante, @nombre, @apellido;

	WHILE @@FETCH_STATUS = 0
	BEGIN
		DECLARE @idCuota INT,
        @montoOriginal DECIMAL(10,2),
        @idCuatrimestre INT,
        @anioCarrera INT,
        @porcentajeInteres FLOAT,
        @montoConInteres DECIMAL(10,2);

		-- Seleccionamos la cuota vencida de este estudiante
		SELECT TOP 1 
			@idCuota = c.idCuota,
			@montoOriginal = c.monto,
			@idCuatrimestre = c.idCuatrimestre
		FROM universidad.Cuota c
		WHERE c.idEstudiante = @idEstudiante AND c.estadoPago = 'vencida';

		SET @anioCarrera = CASE 
			WHEN @idCuatrimestre IN (1,2) THEN 2
			WHEN @idCuatrimestre IN (3,4) THEN 1
			WHEN @idCuatrimestre IN (5,6) THEN 0
		END;

		SELECT @porcentajeInteres = porcentajeInteres
		FROM universidad.InteresPorMora
		WHERE anioCarrera = @anioCarrera;

		SET @montoConInteres = @montoOriginal + (@montoOriginal * @porcentajeInteres)

		INSERT INTO universidad.CuentaCorriente (idMovimiento,idEstudiante, fecha, concepto, monto, estado)
		VALUES (@idMovimiento, @idEstudiante, CAST(GETDATE() AS DATE), CONCAT('Inter�s por mora cuota #', @idCuota), @montoConInteres, 'PENDIENTE');

		FETCH NEXT FROM cursorEstudiantesCuotas INTO @idEstudiante, @nombre, @apellido;
		END

		CLOSE cursorEstudiantesCuotas;
		DEALLOCATE cursorEstudiantesCuotas;
	END
END;

-- 65. Emitir factura agrupando todas las cuotas impagas del mes.
create or alter procedure universidad.TotalFacturasImpagas (@idEstudiante int)
as
begin
	begin try
		begin transaction

		declare @idFactura int;
		declare @mes int = month(cast(getdate() as date));
		declare @anio int = year(cast(getdate() as date));
		declare @montoTotal  int;
		declare @estadoPago varchar(20);
		declare @nuevoIdFactura int;

		select @idFactura = f.idFactura
			from universidad.Factura as f
			inner join universidad.Cuota as c on f.idFactura = c.idFactura
			where month(fechaEmision) = @mes and 
				year(fechaEmision) = @anio and
				c.estadoPago <> 'PAGADA' and
				@idEstudiante = f.idEstudiante

		select @nuevoIdFactura = isnull(max(idFactura), 0) + 1 from universidad.Factura;

		select @montoTotal = isnull(sum(monto), 0) from universidad.Cuota where idFactura = @idFactura and estadoPago <> 'PAGADA';

		insert universidad.Factura values (@nuevoIdFactura, @idEstudiante, @mes, @anio, getdate(), cast(dateadd(day, 30, GETDATE()) as date), @montoTotal, 'TOTAL PENDIENTE')

		commit transaction;
	end try

	begin catch
		if @@TRANCOUNT > 0
			rollback transaction;
	end catch

end

-- 66.Reinscribir a un estudiante dado de baja y actualizar su estado.
create or alter procedure universidad.ActualizarEstadoAlta (@idEstudiante int, @idCurso int)
as
begin
    begin try
        begin transaction
            
            declare @nuevoIdMatricula int;
            declare @anio int = year(getdate())
            declare @monto int;
            declare @idMateria int;

            select @nuevoIdMatricula = isnull(max(idMatricula), 0) + 1 from universidad.Matriculacion

            select @idMateria = idMateria from universidad.Cursos where idCurso = @idCurso

            select @monto = costoCursoMensual from universidad.Materias where idMateria = @idMateria

            insert into universidad.Inscripciones values (@idEstudiante, @idCurso, getdate(), 0, 0, 0, 0, 0)

            insert into universidad.Matriculacion values (@nuevoIdMatricula, @idEstudiante, @anio, cast(dateadd(day, 30, getdate()) as date), @monto, 'PENDIENTE');

            update universidad.Estudiante set estado = 'Activo' where idEstudiante = @idEstudiante

        commit transaction
    end try

    begin catch
        if @@TRANCOUNT > 0
            rollback transaction
    end catch

 end

-- 67.Registrar inscripción a curso y generar ítem de factura correspondiente.
create or alter procedure universidad.GenerarItemFactura (
	@idEstudiante int, @idCurso int)
as
begin
	begin try
		begin transaction

			declare @nuevoIdFactura int
			declare @anio int = year(getdate())
			declare @mes int = month(getdate())
            declare @montoTotal int;
			declare @idMateria int;

            select @nuevoIdFactura = isnull(max(idFactura), 0) + 1 from universidad.Factura

            select @idMateria = idMateria from universidad.Cursos where idCurso = @idCurso

            select @montoTotal = costoCursoMensual from universidad.Materias where idMateria = @idMateria
	
			insert into universidad.Inscripciones values (@idEstudiante, @idCurso, getdate(), 0, 0, 0, 0, 0)

			insert into universidad.Factura values (@nuevoIdFactura, @idEstudiante, @mes, @anio, getdate(), cast(dateadd(day, 30, getdate()) as date), @montoTotal, 'PENDIENTE')

			insert into universidad.itemfactura values (@nuevoIdFactura, @idCurso)

		commit transaction
	end try

	begin catch
        if @@TRANCOUNT > 0
            rollback transaction
    end catch
end
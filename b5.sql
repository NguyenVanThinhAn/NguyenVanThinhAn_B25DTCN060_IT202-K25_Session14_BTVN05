SET SQL_SAFE_UPDATES = false;
DROP DATABASE IF EXISTS test;
CREATE DATABASE test;

USE test;

-- 5 bảng: patient(id,name), doctor(id,name), department(id,name)
-- bed(id,department_id,patient_id) - patient_id NULL = giường trống
-- appointment(id,patient_id,doctor_id,department_id,app_time)
-- khi truyền vào mã bệnh nhân, bác sĩ, thời gian và khoa:
	-- bệnh nhân chưa nội trú, khoa tồn tại, còn giường trống thì tiếp tục
    -- tạo lịch hẹn, gán giường cho bệnh nhân (double check sau khi gán)

CREATE TABLE patient (
    patient_id INT PRIMARY KEY,
    name VARCHAR(255)
);

CREATE TABLE doctor (
    doctor_id INT PRIMARY KEY,
    name VARCHAR(255)
);

CREATE TABLE department (
    department_id INT PRIMARY KEY,
    name VARCHAR(255)
);

CREATE TABLE bed (
    bed_id INT PRIMARY KEY,
    department_id INT,
    patient_id INT NULL,
    FOREIGN KEY (department_id) REFERENCES department(department_id),
    FOREIGN KEY (patient_id) REFERENCES patient(patient_id)
);

CREATE TABLE appointment (
    appointment_id INT AUTO_INCREMENT PRIMARY KEY,
    patient_id INT,
    doctor_id INT,
    department_id INT,
    app_time DATETIME,
    FOREIGN KEY (patient_id) REFERENCES patient(patient_id),
    FOREIGN KEY (doctor_id) REFERENCES doctor(doctor_id),
    FOREIGN KEY (department_id) REFERENCES department(department_id)
);

INSERT INTO patient(patient_id, name) VALUES (1, 'Nguyen Van A'), (2, 'Tran Thi B'), (3, 'Le Van C');
INSERT INTO doctor(doctor_id, name) VALUES (1, 'Dr. Smith'), (2, 'Dr. John');
INSERT INTO department(department_id, name) VALUES (1, 'Cardiology'), (2, 'Neurology');

INSERT INTO bed(bed_id, department_id, patient_id) VALUES (101, 1, NULL), (102, 1, 2);
INSERT INTO bed(bed_id, department_id, patient_id) VALUES (201, 2, 3);

SET autocommit = 0;

DELIMITER //
CREATE PROCEDURE process_admission(IN p_id INT, IN doc_id INT, IN time_in DATETIME, IN dept_id INT, OUT msg_out VARCHAR(255))
BEGIN
    DECLARE isMissingData BOOLEAN;
    DECLARE target_bed_id INT;

    SET isMissingData = isMissingData OR (p_id NOT IN (
        SELECT patient_id FROM patient
    ));

    SET isMissingData = isMissingData OR (doc_id NOT IN (
        SELECT doctor_id FROM doctor
    ));

    SET isMissingData = isMissingData OR (dept_id NOT IN (
        SELECT department_id FROM department
    ));

    IF isMissingData THEN
        SIGNAL SQLSTATE '45000'
        SET message_text = "ID patient doctor, department phải tồn tại";
    END IF;

    IF p_id IN (SELECT patient_id FROM bed WHERE patient_id IS NOT NULL) THEN
        SIGNAL SQLSTATE '45000'
        SET message_text = "bệnh nhân đang nội trú, không thể nhập viện";
    END IF;


    START TRANSACTION;

    INSERT INTO appointment(patient_id, doctor_id, department_id, app_time)
    VALUES (p_id, doc_id, dept_id, time_in);

    SELECT bed_id INTO target_bed_id
    FROM bed
    WHERE department_id = dept_id AND patient_id IS NULL
    LIMIT 1;

    UPDATE bed
    SET patient_id = p_id
    WHERE bed_id = target_bed_id;

    SET msg_out = "Thành công!";

    IF (SELECT patient_id FROM bed WHERE bed_id = target_bed_id) != p_id OR target_bed_id IS NULL THEN
        SET msg_out = "Thất bại";
        ROLLBACK;
    END IF;

    COMMIT;
END //
DELIMITER ;

CALL process_admission(1, 1, '2026-05-15 08:00:00', 1, @msg1);
SELECT @msg1;

INSERT INTO patient(patient_id, name) VALUES (4, 'Pham Thi D');
CALL process_admission(4, 2, '2026-05-16 09:00:00', 2, @msg2);
SELECT @msg2;

CALL process_admission(2, 1, '2026-05-17 10:00:00', 1, @msg3);
SELECT @msg3;

INSERT INTO patient(patient_id, name) VALUES (5, 'Hoang Van E');
CALL process_admission(5, 1, '2026-05-18 11:00:00', 99, @msg4);
SELECT @msg4;
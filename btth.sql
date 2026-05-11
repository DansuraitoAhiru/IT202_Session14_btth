USE RikkeiClinicDB;

CREATE TABLE Products (
    product_id INT AUTO_INCREMENT PRIMARY KEY,
    name VARCHAR(150) NOT NULL,
    price DECIMAL(18,2) NOT NULL,
    stock INT NOT NULL DEFAULT 0
);

CREATE TABLE Wallets (
    patient_id INT PRIMARY KEY,
    balance DECIMAL(18,2) NOT NULL DEFAULT 0,
    status VARCHAR(20) NOT NULL DEFAULT 'Active', -- 'Active', 'Inactive'
    FOREIGN KEY (patient_id) REFERENCES Patients(patient_id)
);

INSERT INTO Products (name, price, stock) 
VALUES
	('May do huyet ap Omron', 850000.00, 20),
	('May do duong huyet', 450000.00, 15);
    
INSERT INTO Wallets (patient_id, balance, status) 
VALUES
	(1, 500000000.00, 'Active'),    -- Test Case 1: Đủ tiền thanh toán
	(2, 50000.00, 'Active'),     -- Test Case 3: Cháy ví (Chỉ có 50k, không đủ khám 200k)
	(3, 1000000.00, 'Inactive'); -- Test Case 2: Nhiều tiền nhưng thẻ bị khóa

-- code và phân tích
delimiter //
create procedure ProcessEquipmentPurchase(
	-- các tham số đầu vào, ngoài ra trả về thông báo dùng out nhưng có thể dùng lệnh select nó ra lun
	in p_patient_id int,     -- mã bệnh nhân
    in p_product_id int,     -- mã sản phẩm
    in p_quantity int        -- số lượng muốn mua
)
begin
	-- khai báo các biến tạm để thuận tiện cho việc so sánh
	declare v_stock int;
    declare v_price decimal(18, 2);
    declare v_total_price decimal(18, 2);
    declare v_balance decimal(18, 2);
    declare v_status varchar(20);
    
    start transaction;    -- đặt ở đây vì ko thể khai báo biến trong transaction
    select stock, price into v_stock, v_price from Products
    where product_id = p_product_id;
    if v_stock < p_quantity then        -- if tồn kho < số lượng mua
		rollback;                       -- trả về nguyên trạng và báo lỗi
		signal sqlstate '45000'
        set message_text = 'Thất bại: Kho không đủ sản phẩm';
	end if;
    
    set v_total_price = v_price * p_quantity;     -- tính tổng tiền thanh toán
    
    select balance, status into v_balance, v_status from Wallets
    where patient_id = p_patient_id;
    if v_balance < v_total_price then        -- tương tự nếu số dư ví < tổng tiền rollback và báo lỗi
		rollback;
		signal sqlstate '45000'
        set message_text = 'Thất bại: Số dư ví không đủ';
	end if;
    
    if v_status = 'Inactive' then          -- tương tự với tài khoản bị khóa thì rollback và báo lỗi
		rollback;
		signal sqlstate '45000'
        set message_text = 'Thất bại: Ví đang bị khóa';
	end if;
    
    -- ko dính những cái if trên thì bắt đầu cập nhật
    update Products
	set stock = stock - p_quantity
	where product_id = p_product_id;
    
    update Wallets
    set balance = balance - v_total_price
    where patient_id = p_patient_id;
    
    commit;   -- đặt commit sau lệnh update vì commit sẽ giúp xác nhận toàn bộ thành công và lưu dữ liệu vĩnh viễn trường hợp bị ngắt thì commit sẽ chỉ lưu trạng thái ví bị trừ tiền tạm thời, sau khi kết nối lại sẽ tự rollback lại và thực hiện lệnh lại
    select 'Thành công: Đã xử lý đơn hàng' as message;
end //
delimiter ;

-- test
-- thành công
call ProcessEquipmentPurchase(1, 2, 1);

-- out of stock
call ProcessEquipmentPurchase(1, 1, 36);

-- nghèo, ví ko đủ
call ProcessEquipmentPurchase(2, 2, 10);

-- ví inactive
call ProcessEquipmentPurchase(3, 1, 1);

drop procedure ProcessEquipmentPurchase;
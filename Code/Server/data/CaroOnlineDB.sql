-- Tạo database CaroOnlineDB cho CaroOnline Server (chạy lại nhiều lần không lỗi).
-- Chạy bằng SSMS hoặc: sqlcmd -S "(localdb)\MSSQLLocalDB" -E -f 65001 -i CaroOnlineDB.sql

IF DB_ID(N'CaroOnlineDB') IS NULL
    CREATE DATABASE CaroOnlineDB;
GO

USE CaroOnlineDB;
GO

IF OBJECT_ID(N'dbo.Users', N'U') IS NULL
CREATE TABLE dbo.Users (
    Id          INT IDENTITY(1,1) PRIMARY KEY,
    Username    NVARCHAR(50)  NOT NULL UNIQUE,
    Password    NVARCHAR(256) NOT NULL,              -- SHA-256 hex in hoa, khớp Database.Hash()
    DisplayName NVARCHAR(100) NULL,
    Role        NVARCHAR(20)  NOT NULL DEFAULT 'User'   CHECK (Role IN ('User', 'Admin')),
    Status      NVARCHAR(20)  NOT NULL DEFAULT 'Active' CHECK (Status IN ('Active', 'Locked')),
    CreatedAt   DATETIME      NOT NULL DEFAULT GETDATE()
);
GO

IF OBJECT_ID(N'dbo.MatchHistory', N'U') IS NULL
CREATE TABLE dbo.MatchHistory (
    Id         INT IDENTITY(1,1) PRIMARY KEY,
    RoomId     NVARCHAR(50)  NOT NULL,
    PlayerOne  NVARCHAR(50)  NOT NULL,
    PlayerTwo  NVARCHAR(50)  NOT NULL,
    Result     NVARCHAR(50)  NOT NULL,
    StartedAt  DATETIME2     NOT NULL,
    FinishedAt DATETIME2     NOT NULL,
    TotalMoves INT           NOT NULL,
    MovesJson  NVARCHAR(MAX) NULL
);
GO

-- Tài khoản demo (dữ liệu giả lập), mật khẩu: 123456
-- Băm trên VARCHAR để ra cùng byte UTF-8 như C# (NVARCHAR sẽ băm UTF-16, không khớp)
DECLARE @pw NVARCHAR(256) = CONVERT(NVARCHAR(256), HASHBYTES('SHA2_256', CAST('123456' AS VARCHAR(50))), 2);

INSERT INTO dbo.Users (Username, Password, DisplayName, Role)
SELECT v.Username, @pw, v.DisplayName, v.Role
FROM (VALUES (N'admin',   N'Administrator', N'Admin'),
             (N'player1', N'Player 1',      N'User'),
             (N'player2', N'Player 2',      N'User')) AS v(Username, DisplayName, Role)
WHERE NOT EXISTS (SELECT 1 FROM dbo.Users u WHERE u.Username = v.Username);
GO

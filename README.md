# CaroOnline – Game Caro trực tuyến

| | |
|---|---|
| **Mã đề tài** | UDM_16 – Game Caro trực tuyến |
| **Môn học** | Lập trình Ứng dụng Mạng |
| **Mã nhóm** | NET_262701303_10 |
| **Video demo** | https://youtu.be/8-tEwXI0AcU?si=Ws1sVD3fUAJeFobv |
| **Phân công công việc & test case** | [Google Sheets](https://docs.google.com/spreadsheets/d/1pJDCZeqLX1wRMW0Kq0-mPVYd2G9OikZfFuqAlU6eU_M/edit?usp=sharing) |

## Thành viên

| STT | Họ và tên |
|---|---|
| 1 | Nguyễn Thế Hiển |
| 2 | Nguyễn Văn Hậu |
| 3 | Đào Chí Hiếu |
| 4 | Nguyễn Quang Hiếu |
| 5 | Trần Minh Thuận |
| 6 | Lê Thị Huyền Trân |

## Chức năng

- Đăng ký / đăng nhập tài khoản (lưu trong SQL Server, mật khẩu băm SHA-256).
- Xem danh sách người chơi đang online.
- Gửi, chấp nhận hoặc từ chối lời mời thách đấu.
- Server chạy nhiều phòng đấu cùng lúc, mỗi phòng có trạng thái riêng.
- Server kiểm tra nước đi hợp lệ và xác định thắng (5 quân liên tiếp) / hòa (bàn đầy) trên bàn 15×15.
- Giới hạn thời gian mỗi lượt (mặc định 30 giây); hết giờ thì người đang đến lượt bị xử thua.
- Mất kết nối có thể kết nối lại và chơi tiếp trong thời gian cho phép (mặc định 60 giây); quá thời gian thì bị xử thua.
- Lưu lịch sử và kết quả trận đấu (SQL Server và file `match-history.json`), xem lại trong Client.
- Xem danh sách trận đang diễn ra và vào phòng với vai trò khán giả: nhận đầy đủ trạng thái hiện tại khi vào giữa trận, sau đó nhận nước đi và thời gian theo thời gian thực. Khán giả chỉ được xem và có thể rời phòng mà không ảnh hưởng trận đấu.

## Kiến trúc

Mô hình **Client–Server** qua TCP. Server và Client là hai tiến trình WinForms riêng, có thể chạy cùng máy hoặc khác máy trong mạng LAN.

```
 ┌─────────────────────┐   TCP 9000 (Auth)    ┌───────────────────────────────┐
 │  Client (WinForms)  │ ───────────────────▶ │  Server (WinForms)            │
 │  - Đăng nhập/Đăng ký│                      │  ├─ AuthServer ──┐            │
 │  - Sảnh, bàn cờ     │   TCP 9999 (Game)    │  └─ RoomServer   ├─▶ SQL Server│
 │  - Khán giả, lịch sử│ ◀──────────────────▶ │     Manager ─────┘  (Users,   │
 └─────────────────────┘                      │     (nhiều phòng)   MatchHistory)
                                              └───────────────────────────────┘
```

```
Code/
├── CaroOnline.slnx
├── Server/            # CaroOnline.Server – AuthServer, RoomServerManager, GameManager, Database
│   ├── appsettings.example.json
│   └── data/Database.cs
└── Client/            # CaroOnline.Winforms – FormLogin, FormLobby, FormInMatch, SocketManager
    └── clientsettings.json
DOCX/   PPTX/   Extra/
```

## Protocol

### Auth (TCP, mặc định cổng 9000)

Mỗi kết nối gửi **một dòng** văn bản UTF-8 kết thúc bằng `\n`, nhận **một dòng** trả lời rồi đóng. Các trường cách nhau bởi `|`, giá trị được mã hóa Base64. Timeout 5 giây.

| Yêu cầu | Trả lời |
|---|---|
| `LOGIN\|b64(user)\|b64(pass)` | `OK\|b64(role)\|b64(displayName)` hoặc `ERR\|b64(lỗi)` |
| `REGISTER\|b64(user)\|b64(pass)\|b64(displayName)` | `OK\|b64(thông báo)` hoặc `ERR\|b64(lỗi)` |

### Game (TCP, mặc định cổng 9999)

- **Khung message:** 4 byte độ dài (int32, big-endian) + payload JSON UTF-8. Độ dài phải nằm trong `(0, MaxFrameBytes]`, khung chưa đọc đủ thì không được xử lý.
- **Cấu trúc message:** một đối tượng `Message` chung với trường `Type` và các trường tùy loại: `Data`, `X`, `Y`, `PlayerIndex`, `Name`, `TargetName`, `ResumeToken`, `RoomId`, `Result`, `Board`, `Moves`, `TurnDeadlineUtc`, `IsSpectator`, `ErrorCode`, `Players`, `Rooms`, `History`.

**Thiết lập – duy trì – kết thúc kết nối**

1. Client kết nối và gửi `HELLO` (tên, kèm `ResumeToken` nếu kết nối lại) trong `HandshakeTimeoutSeconds`.
2. Server trả `WELCOME` (kèm `ResumeToken`), rồi gửi `PLAYER_LIST`, `ROOM_LIST`. Nếu đang trong trận, server gửi lại `ROOM_STATE` đầy đủ.
3. Trong phiên: Client gửi `PING`, server trả `PONG`.
4. Khi mất kết nối: server báo `PLAYER_DISCONNECTED` cho đối thủ và giữ chỗ trong `ReconnectSeconds`. Kết nối lại thành công thì báo `PLAYER_RECONNECTED`, quá hạn thì xử thua (`..._WIN_BY_DISCONNECT`).

| Client → Server | Server → Client |
|---|---|
| `HELLO`, `PING` | `WELCOME`, `PONG`, `INFO`, `ERROR` |
| `GET_PLAYERS`, `GET_ROOMS`, `GET_HISTORY` | `PLAYER_LIST`, `ROOM_LIST`, `HISTORY_LIST` |
| `CHALLENGE`, `CHALLENGE_ACCEPT`, `CHALLENGE_REJECT` | `CHALLENGE`, `CHALLENGE_REJECT`, `CHALLENGE_CANCEL` |
| `MOVE`, `UNDO`, `NEW_GAME`, `LEAVE_ROOM` | `ROOM_STATE`, `MOVE`, `TURN`, `TURN_TIMER`, `GAME_OVER` |
| `JOIN_SPECTATOR` | `PLAYER_DISCONNECTED`, `PLAYER_RECONNECTED` |

**Kết quả trận (`Result`):** `PLAYER_ONE_WIN`/`PLAYER_TWO_WIN` kèm hậu tố `_BY_TIMEOUT`, `_BY_FORFEIT` (rời phòng), `_BY_DISCONNECT`, hoặc `DRAW` (hòa).

**Mã lỗi (`ERROR.ErrorCode`):** `HELLO_REQUIRED`, `INVALID_LOGIN`, `INVALID_FRAME`, `INVALID_JSON`, `UNKNOWN_MESSAGE`, `INVALID_MOVE`, `NOT_A_PLAYER`, `NOT_IN_ROOM`, `SPECTATOR_READ_ONLY`, `UNDO_NOT_ALLOWED`.

## Yêu cầu môi trường

- Windows 10/11.
- .NET SDK 10 (Server dùng `net10.0-windows`, Client dùng `net9.0-windows`; SDK 10 build được cả hai).
- SQL Server: **LocalDB** (cài sẵn cùng Visual Studio) là đủ; SQL Server Express/Developer cũng được.

## Database

Script [`Code/Server/data/CaroOnlineDB.sql`](Code/Server/data/CaroOnlineDB.sql) tạo database `CaroOnlineDB`, hai bảng `Users`, `MatchHistory` và tài khoản demo. Chạy lại nhiều lần không lỗi.

```powershell
sqlcmd -S "(localdb)\MSSQLLocalDB" -E -f 65001 -i Code/Server/data/CaroOnlineDB.sql
```

Hoặc mở file trong SSMS / Visual Studio (SQL Server Object Explorer) rồi Execute.

| Tài khoản demo | Mật khẩu | Vai trò |
|---|---|---|
| `admin` | `123456` | Admin |
| `player1` | `123456` | User |
| `player2` | `123456` | User |

- `Users(Id, Username, Password, DisplayName, Role, Status, CreatedAt)`: `Password` là SHA-256 dạng hex in hoa, `Role` là `Admin`/`User`, `Status` là `Active`/`Locked`.
- `MatchHistory(Id, RoomId, PlayerOne, PlayerTwo, Result, StartedAt, FinishedAt, TotalMoves, MovesJson)`.

## Cấu hình

### Server: `Code/Server/appsettings.json`

File này **không được commit** vì chứa chuỗi kết nối DB. Tạo từ file mẫu:

```powershell
Copy-Item Code/Server/appsettings.example.json Code/Server/appsettings.json
```

File mẫu đã trỏ tới LocalDB bằng tài khoản Windows, nên trên máy có LocalDB chỉ cần chạy script database là dùng được ngay. Nếu dùng SQL Server khác, sửa `ConnectionString`, ví dụ `Server=.\SQLEXPRESS;Database=CaroOnlineDB;Trusted_Connection=True;TrustServerCertificate=True;`.

**Nhóm dùng chung một database qua Tailscale:** mỗi thành viên đặt `ConnectionString` trỏ tới IP Tailscale của máy chứa DB và tài khoản SQL được cấp, ví dụ `Server=<ip-tailscale>,1433;Database=CaroOnlineDB;User Id=<tài-khoản>;Password=<mật-khẩu>;TrustServerCertificate=True;`. Không commit file này.

| Khóa | Mặc định | Ý nghĩa |
|---|---|---|
| `ListenAddress` | `0.0.0.0` | IP mà Game Server lắng nghe |
| `Port` | `9999` | Cổng Game Server |
| `AuthPort` | `9000` | Cổng Auth Server (phải khác `Port`) |
| `ConnectionString` | – | Chuỗi kết nối SQL Server (bắt buộc) |
| `MaxConnections` | `15` | Số client tối đa |
| `MaxFrameBytes` | `65536` | Kích thước tối đa một message |
| `HandshakeTimeoutSeconds` | `10` | Thời gian chờ `HELLO` |
| `TurnSeconds` | `30` | Thời gian mỗi lượt |
| `ReconnectSeconds` | `60` | Thời gian cho phép kết nối lại |
| `MaxSpectatorsPerRoom` | `13` | Số khán giả tối đa mỗi phòng |
| `HistoryFile` | `match-history.json` | File lưu lịch sử trận |
| `ClientAddress` | `127.0.0.1` | Hiện chưa được code sử dụng (chỉ kiểm tra không rỗng) |

### Client: `Code/Client/clientsettings.json`

| Khóa | Mặc định | Ý nghĩa |
|---|---|---|
| `ServerAddress` | `127.0.0.1` | IP máy chạy Server |
| `ServerPort` | `9999` | Cổng Game Server |
| `AuthPort` | `9000` | Cổng Auth Server |
| `ConnectTimeoutSeconds` | `10` | Timeout khi kết nối |
| `MaxFrameBytes` | `65536` | Kích thước tối đa một message |

Địa chỉ server cũng có thể nhập trực tiếp trên màn hình đăng nhập.

## Cách chạy (từ lúc clone)

Mọi lệnh dưới đây chạy trong PowerShell, **tại thư mục gốc của repo** (thư mục chứa `README.md`).

1. Clone repo:

   ```powershell
   git clone https://github.com/hiennguyen-studio/CaroOnline.git
   cd CaroOnline
   ```
2. Tạo database trên LocalDB:

   ```powershell
   sqlcmd -S "(localdb)\MSSQLLocalDB" -E -f 65001 -i Code/Server/data/CaroOnlineDB.sql
   ```

   Nếu máy không có `sqlcmd`: mở `Code/Server/data/CaroOnlineDB.sql` bằng SSMS hoặc Visual Studio (SQL Server Object Explorer, server `(localdb)\MSSQLLocalDB`) rồi Execute, hoặc cài bằng `winget install sqlcmd`.
3. Tạo file cấu hình Server từ file mẫu (đã trỏ sẵn tới LocalDB):

   ```powershell
   Copy-Item Code/Server/appsettings.example.json Code/Server/appsettings.json
   ```
4. Build:

   ```powershell
   dotnet build Code/CaroOnline.slnx
   ```
5. Chạy Server, rồi bấm **START SERVER**. Log phải hiện "Kết nối SQL Server thành công", Auth Server cổng 9000 và Game Server cổng 9999:

   ```powershell
   dotnet run --project Code/Server
   ```
6. Mở **một cửa sổ PowerShell mới** (cửa sổ cũ đang chạy Server), `cd` vào thư mục repo và chạy Client. Mỗi người chơi hoặc khán giả là một Client, mỗi Client một cửa sổ PowerShell:

   ```powershell
   dotnet run --project Code/Client
   ```
7. Trên màn hình đăng nhập: IP máy để `127.0.0.1:9999`, đăng nhập bằng tài khoản demo (`admin`, `player1`, `player2`, mật khẩu `123456`) hoặc đăng ký tài khoản mới, rồi vào sảnh để thách đấu hoặc xem trận.

Khi chạy khác máy: mở cổng 9000 và 9999 trên firewall của máy Server, đặt `ServerAddress` của Client là IP LAN của máy Server.

## Giới hạn

- Mật khẩu gửi qua kênh Auth chỉ được mã hóa Base64, **không mã hóa đường truyền** (không TLS); chỉ nên dùng trong mạng LAN/demo.
- Mật khẩu lưu bằng SHA-256 không có salt.
- Chỉ hỗ trợ Windows (WinForms).

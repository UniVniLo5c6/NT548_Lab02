# NT548 — Bài thực hành 02

Triển khai hạ tầng AWS và ứng dụng microservices bằng Terraform,
CloudFormation, GitHub Actions, Docker, Kubernetes và SonarQube.

## 1. Môi trường

- Ubuntu trên WSL 2.
- AWS Academy Learner Lab, region us-east-1.
- AWS CLI v2, Terraform, Git, Docker Engine và Minikube.
- Python, cfn-lint, Taskcat và SonarScanner for Python.
- GitHub Actions và SonarQube Community Build.

## 2. Cấu trúc repository

- terraform/: cấu hình hạ tầng Terraform.
- cloudformation/: template CloudFormation dạng nested stacks.
- microservices/catalog/: service danh mục sản phẩm.
- microservices/gateway/: service gọi catalog.
- microservices/k8s/app.yaml: cấu hình Kubernetes.
- .github/workflows/: workflow GitHub Actions.
- tests/: script kiểm tra hạ tầng Lab 1.

## 3. Câu 1 — Terraform và GitHub Actions

Từ thư mục gốc repository, chạy:

    terraform -chdir=terraform init
    terraform -chdir=terraform validate
    terraform -chdir=terraform plan

Lần thực hiện sử dụng Learner Lab tại us-east-1 và EC2 key pair vockey.
Terraform state được lưu trên S3. Khi đổi tài khoản AWS, cần cấu hình
backend phù hợp trước khi chạy init.

Workflow Terraform CI chạy validate và Checkov. Workflow Terraform Deploy
chạy thủ công; cần xem Plan trước khi chọn Apply.

Deploy sử dụng các GitHub Secrets AWS_ACCESS_KEY_ID,
AWS_SECRET_ACCESS_KEY, AWS_SESSION_TOKEN, TF_SSH_CIDR và
FLOW_LOGS_BUCKET_ARN. Credentials Learner Lab là tạm thời và cần được
cập nhật khi hết hạn. Không commit credentials hoặc Terraform state.

Kiểm tra hạ tầng Lab 1:

    bash tests/test.sh nt548-tf us-east-1

Lần kiểm tra đã ghi nhận 14/14 test đạt.

## 4. Câu 2 — CloudFormation và CodePipeline

Các template CloudFormation nằm trong thư mục cloudformation/.

Kiểm tra template cha:

    aws cloudformation validate-template --region us-east-1 \
      --template-body file://cloudformation/main.yaml

Kiểm tra bằng cfn-lint, sau khi đã cài công cụ trong môi trường WSL:

    "$HOME/.venvs/nt548-cfn/bin/cfn-lint" \
      --non-zero-exit-code error \
      cloudformation/ec2.yaml cloudformation/main.yaml \
      cloudformation/nat.yaml cloudformation/route-tables.yaml \
      cloudformation/security-groups.yaml cloudformation/vpc.yaml

Template cha dùng đường dẫn cục bộ tới nested stacks. Trước khi triển khai,
cần package các template con lên S3:

    aws cloudformation package --region us-east-1 \
      --template-file cloudformation/main.yaml \
      --s3-bucket TEN_BUCKET_CUA_BAN \
      --s3-prefix packaged \
      --output-template-file cloudformation/packaged.yaml

Thay TEN_BUCKET_CUA_BAN bằng bucket phù hợp. Khi chạy Taskcat với nested
stacks đã package, cấu hình template trỏ tới packaged.yaml.

Taskcat đã tạo stack thử thành công với trạng thái CREATE_COMPLETE. Mã
CloudFormation đã được đưa lên CodeCommit. CodeBuild và CodePipeline chưa
được kiểm thử đầy đủ vì Learner Lab từ chối codebuild:CreateProject bằng
explicitDeny. Taskcat tạo tài nguyên AWS thật và mặc định dọn stack thử.

## 5. Câu 3 — Microservices và CI/CD

Ứng dụng gồm hai service Python:

- catalog trả danh sách sản phẩm.
- gateway gọi catalog qua HTTPS.

Build image:

    docker build -t nt548-catalog:local microservices/catalog
    docker build -t nt548-gateway:local microservices/gateway

Khởi động Minikube và nạp image:

    minikube start --driver=docker
    minikube image load nt548-catalog:local
    minikube image load nt548-gateway:local

Tạo chứng chỉ tự ký dùng trong lab:

    mkdir -p "$HOME/.local/share/nt548-tls"
    chmod 700 "$HOME/.local/share/nt548-tls"
    openssl req -x509 -newkey rsa:2048 -nodes \
      -keyout "$HOME/.local/share/nt548-tls/server.key" \
      -out "$HOME/.local/share/nt548-tls/server.crt" \
      -days 30 -subj "/CN=catalog" \
      -addext "subjectAltName=DNS:catalog,DNS:localhost,IP:127.0.0.1"
    chmod 600 "$HOME/.local/share/nt548-tls/server.key"

Tạo Kubernetes Secret, triển khai và kiểm tra:

    minikube kubectl -- create secret generic nt548-tls \
      --from-file=server.crt="$HOME/.local/share/nt548-tls/server.crt" \
      --from-file=server.key="$HOME/.local/share/nt548-tls/server.key" \
      --dry-run=client -o yaml | minikube kubectl -- apply -f -
    minikube kubectl -- apply -f microservices/k8s/app.yaml
    minikube kubectl -- rollout status deployment/catalog --timeout=120s
    minikube kubectl -- rollout status deployment/gateway --timeout=120s
    minikube kubectl -- get pods,services

Chứng chỉ trên chỉ dành cho lab và có hạn 30 ngày. Không commit server.key.

Kiểm tra gateway:

    minikube kubectl -- exec deployment/gateway -- python -c \
      "import ssl; from urllib.request import urlopen; ctx = ssl.create_default_context(cafile='/tls/server.crt'); print(urlopen('https://localhost:8000/products', context=ctx, timeout=10).read().decode())"

Kết quả mong đợi chứa Laptop, Keyboard và Mouse.

### GitHub Actions và SonarQube

- Microservices CI build Docker image, tạo cluster kind tạm, triển khai và
  kiểm tra API HTTPS.
- SonarQube CI tạo SonarQube tạm trên GitHub-hosted runner, phân tích mã
  và kiểm tra Quality Gate.
- SonarQube trên WSL là server riêng cho phân tích cục bộ.

Microservices CI đã chạy thành công. SonarQube CI đã phân tích thành công
và Quality Gate PASSED. Chưa có báo cáo test coverage.

## 6. Chi phí và dọn dẹp

NAT Gateway, EC2, S3 và các dịch vụ AWS khác có thể phát sinh chi phí.
Kiểm tra và dọn tài nguyên AWS sau khi hoàn thành thực hành.

Khi tạm ngừng làm việc:

    minikube stop
    docker stop nt548-sonarqube

Hai lệnh trên dừng dịch vụ và giữ dữ liệu để sử dụng lại.


### Giới hạn IAM trong Learner Lab

Hai EC2 không được gắn IAM instance profile. Learner Lab từ chối tạo IAM
role riêng và mô phỏng việc gắn profile có sẵn trả về explicitDeny.
Checkov ghi nhận ngoại lệ CKV2_AWS_41 cho hai EC2. Vì vậy, không coi
chức năng Systems Manager qua IAM profile là đã triển khai.

### Kiểm tra lại quyền Learner Lab

Kiểm tra lại ngày 05/12/2026 cho kết quả:

- codebuild:ListProjects: AccessDeniedException.
- codebuild:CreateProject: explicitDeny.
- codebuild:StartBuild: implicitDeny.
- iam:CreateRole: implicitDeny.
- codepipeline:CreatePipeline: allowed theo IAM simulation.

Vì CodeBuild bị giới hạn quyền, chưa thể kiểm thử pipeline CodeCommit →
CodeBuild → CloudFormation đầy đủ trong tài khoản Learner Lab này.

### Kết quả quét Trivy

Trivy CI quét hai image catalog và gateway với mức HIGH và CRITICAL.
Sau khi cập nhật các gói trong image, lần quét CI ghi nhận mỗi image
có 47 phát hiện trong các gói Debian. Bước kiểm tra dùng
`--ignore-unfixed` để kiểm tra những lỗ hổng đã có bản sửa; các lỗ hổng
chưa có bản sửa vẫn được hiển thị trong báo cáo quét đầy đủ.

Các workflow SonarQube CI, Microservices CI và Trivy CI đều chạy thành
công trên commit 0603bec.

### Kết quả dọn dẹp tài nguyên AWS

Sau khi hoàn thành thực hành, hạ tầng Terraform đã được dọn dẹp.
Kết quả kiểm tra trong vùng `us-east-1`:

- NAT Gateway của lab ở trạng thái `deleted`.
- Hai EC2 của lab ở trạng thái `terminated`.
- Không còn Elastic IP hoặc EC2 Instance Connect Endpoint được liệt kê.
- Terraform state không còn tài nguyên được quản lý.
- Không còn EBS volume trong vùng kiểm tra.
- Các bucket S3 dùng cho Terraform state, Flow Logs và Taskcat đã được xóa.

Các kết quả trên chỉ phản ánh những tài nguyên và vùng đã kiểm tra;
chưa xác nhận mọi dịch vụ và mọi vùng trong tài khoản AWS.

Sau khi dọn dẹp, có thể chọn **End Lab** trên trang Learner Lab.

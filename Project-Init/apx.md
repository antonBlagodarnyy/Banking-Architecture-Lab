curl -s https://start.spring.io/starter.zip \
-d type=maven-project \
-d language=java \
-d javaVersion=21 \
-d groupId=com.anton.bankinglab \
-d artifactId=banking-lab-apx \
-d name=BankingLab \
-d packageName=com.anton.bankinglab.apx \
-d dependencies=web,data-jpa,mysql,validation \
-o apx.zip

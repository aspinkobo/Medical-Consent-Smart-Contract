# 🏥 Medical Consent Smart Contract

A blockchain-based solution for managing medical data consent between patients and researchers. This smart contract enables patients to grant, revoke, and manage permissions for their medical data usage in research and treatment scenarios.

## 🌟 Features

- 👤 **Patient Registration**: Secure patient profile management
- ✅ **Consent Management**: Grant consent with specific purposes and data types
- ⏰ **Time-bound Permissions**: Set expiration dates for consent
- 🔄 **Consent Extension**: Extend existing consent duration
- ❌ **Revocation**: Instantly revoke consent at any time
- 🔍 **Verification**: Real-time consent validation for researchers
- 📊 **Status Tracking**: Monitor consent status (active, expired, revoked)

## 🚀 Getting Started

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Stacks wallet for testing

### Installation

1. Clone this repository
2. Navigate to the project directory
3. Run Clarinet commands to deploy and test

```bash
clarinet check
```

```bash
clarinet test
```

```bash
clarinet deploy
```

## 📖 Usage

### For Patients

#### 1. Register as a Patient 👥
```clarity
(contract-call? .medical-consent register-patient "John Doe" "john@email.com" "+1234567890")
```

#### 2. Grant Consent 📝
```clarity
(contract-call? .medical-consent grant-consent 
  'ST1RESEARCHER123 
  "Cancer research study" 
  (list "blood-work" "genetic-data" "medical-history") 
  u1000)
```

#### 3. Revoke Consent 🚫
```clarity
(contract-call? .medical-consent revoke-consent u1)
```

#### 4. Extend Consent ⏳
```clarity
(contract-call? .medical-consent extend-consent u1 u500)
```

### For Researchers

#### 1. Verify Consent ✔️
```clarity
(contract-call? .medical-consent verify-consent u1)
```

#### 2. Check Consent Status 📊
```clarity
(contract-call? .medical-consent get-consent-status u1)
```

#### 3. Get Research Consents 📋
```clarity
(contract-call? .medical-consent get-researcher-consents 'ST1RESEARCHER123)
```

### Read-Only Functions

#### Get Patient Information 👤
```clarity
(contract-call? .medical-consent get-patient 'ST1PATIENT123)
```

#### Get Consent Details 📄
```clarity
(contract-call? .medical-consent get-consent u1)
```

#### Check if Consent is Valid ✅
```clarity
(contract-call? .medical-consent is-consent-valid u1)
```

## 🔧 Contract Functions

### Public Functions

| Function | Description | Parameters |
|----------|-------------|------------|
| `register-patient` | Register a new patient | name, email, phone |
| `grant-consent` | Grant consent to researcher | researcher-id, purpose, data-types, duration |
| `revoke-consent` | Revoke existing consent | consent-id |
| `extend-consent` | Extend consent duration | consent-id, additional-blocks |
| `verify-consent` | Verify consent validity | consent-id |
| `update-patient-info` | Update patient information | name, email, phone |
| `deactivate-patient` | Deactivate patient account | none |

### Read-Only Functions

| Function | Description | Parameters |
|----------|-------------|------------|
| `get-patient` | Get patient details | patient-id |
| `get-consent` | Get consent details | consent-id |
| `get-patient-consents` | Get consents between patient and researcher | patient-id, researcher-id |
| `get-researcher-consents` | Get all consents for researcher | researcher-id |
| `is-consent-valid` | Check if consent is currently valid | consent-id |
| `get-consent-status` | Get consent status string | consent-id |
| `get-total-consents` | Get total number of consents | none |

## 🛡️ Security Features

- **Authorization**: Only patients can manage their own consents
- **Expiration**: Automatic consent expiration based on block height
- **Revocation**: Immediate consent invalidation when revoked
- **Validation**: Real-time consent verification for data access

## 📊 Data Structure

### Patient Data
- Name, email, phone number
- Registration timestamp
- Active status

### Consent Data
- Patient and researcher identifiers
- Purpose and data types
- Grant and expiration timestamps
- Revocation status and timestamp
- Active status

## 🔍 Error Codes

| Code | Description |
|------|-------------|
| u100 | Unauthorized access |
| u101 | Patient not found |
| u102 | Consent not found |
| u103 | Consent expired |
| u104 | Consent revoked |
| u105 | Invalid expiry duration |
| u106 | Record already exists |
| u107 | Invalid purpose |

## 🤝 Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Add tests
5. Submit a pull request

## 📄 License

This project is licensed under the MIT License.

## 🆘 Support

For questions and support, please open an issue in the repository.

---

Built with ❤️ using Clarity and Stacks blockchain
```

**Git Commit Message:**
```
feat: implement medical consent smart contract MVP with patient registration and consent management
```

**GitHub Pull Request Title:**
```
🏥 Add Medical Consent Smart Contract MVP
```

**GitHub Pull Request Description:**
```
## 🏥 Medical Consent Smart Contract MVP

This PR introduces a comprehensive medical consent management system built on the Stacks blockchain using Clarity.

### ✨ What's Added

- **Patient Registration System**: Secure patient profile management with contact information
- **Consent Management**: Full lifecycle consent handling (grant, revoke, extend, verify)
- **Time-base

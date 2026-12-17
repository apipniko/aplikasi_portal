const maxSubmissionFileBytes = 20 * 1024 * 1024;

bool isValidSubmissionFileSize(int size) =>
    size > 0 && size <= maxSubmissionFileBytes;

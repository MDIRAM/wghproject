import pytest

import app.uploads as uploads


def test_store_cover_image_writes_valid_image_to_upload_directory(
    tmp_path, monkeypatch
):
    monkeypatch.setattr(uploads, "UPLOAD_DIR", tmp_path)

    url, filename = uploads.store_cover_image(
        b"\x89PNG\r\n\x1a\nvalid-png-signature",
        "image/png",
    )

    assert url == f"/uploads/{filename}"
    assert (tmp_path / filename).read_bytes() == b"\x89PNG\r\n\x1a\nvalid-png-signature"


@pytest.mark.parametrize(
    ("content", "content_type", "status_code"),
    [
        (b"not an image", "image/png", 422),
        (b"\x89PNG\r\n\x1a\n", "application/octet-stream", 415),
        (b"\x89PNG\r\n\x1a\n" + b"x" * (uploads.MAX_UPLOAD_SIZE + 1), "image/png", 413),
    ],
)
def test_store_cover_image_rejects_invalid_files(
    content, content_type, status_code
):
    with pytest.raises(uploads.InvalidImageUpload) as error:
        uploads.store_cover_image(content, content_type)

    assert error.value.status_code == status_code

import numpy as np
import pytest

from spice.epsspice.ngspice import parse_wrdata


def test_parse_wrdata_singlescale():
    text = " v-sweep  v(p)  i(vs)\n 0.0 0.0 1.2\n 0.5 0.5 1.19\n"
    header, data = parse_wrdata(text)
    assert header == ["v-sweep", "v(p)", "i(vs)"]
    assert data.shape == (2, 3)
    np.testing.assert_allclose(data[:, 2], [1.2, 1.19])


def test_parse_wrdata_scientific_notation():
    _, data = parse_wrdata("frequency vdb(out) vp(out)\n1.000000e+01 2.4e+01 -1.0e-03\n")
    assert data[0, 0] == pytest.approx(10.0)


def test_parse_wrdata_rejects_ragged():
    with pytest.raises(ValueError):
        parse_wrdata("a b c\n1 2\n")


def test_parse_wrdata_rejects_empty():
    with pytest.raises(ValueError):
        parse_wrdata("\n\n")
